-- Tema: cores, métricas e estilos por componente, com herança entre temas.
--
-- Formato da definição (tabela Lua, ver themes/classic.lua):
--   {
--     name    = "dark",
--     extends = "classic",          -- opcional: nome registrado ou Theme; funde por cima
--     colors  = { surface = {r,g,b[,a]}, ... },
--     metrics = { padding = 6, radius = 3, fontSize = 14, ... },
--     styles  = {
--       default = { bg = "@surface", fg = "@text" },          -- base de todos os estilos
--       button  = { bg = "@button", hover = { bg = "@buttonHover" } },
--     },
--   }
--
-- Tokens: um valor string "@nome" é substituído por colors[nome] ou, se não houver,
-- por metrics[nome]. Assim um tema derivado só troca `colors` e os estilos herdados
-- se adaptam.
--
--- Estilos: cada entrada de `styles` é um conjunto de propriedades (bg, fg, borderColor,
--- borderWidth, radius, padding, fontSize, fontPath, ...; o vocabulário é livre) mais
--- sub-tabelas de estado (`hover`, `pressed`, `checked`, `focused`, `disabled`).
--- `extends = "outro"` num estilo herda de outro estilo; sem ele, herda de `default`.
--- A resolução para um elemento (instância > tema, estados) está em render/style.lua.
---Tema: cores, métricas e estilos por componente, com herança entre temas.
---@class GUI.Theme
---@field name string
---@field def GUI.ThemeDefinition
---@field colors table<string, GUI.Color>
---@field metrics table<string, number>
---@field styles table<string, GUI.StyleTable>
---@field skins table<string, table>
---@field _patches table
---@field _images table
---@field _chains table<string, GUI.StyleTable[]>
---@field STATES string[]
local Theme = {}
Theme.__index = Theme

-- Nomes de estado reservados, do mais prioritário ao menos prioritário.
Theme.STATES = { "disabled", "pressed", "checked", "focused", "hover" }
local isState = {}
for _, s in ipairs(Theme.STATES) do isState[s] = true end

local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.render$", "")

local NinePatch = require(prefix .. ".ninepatch")

local registry = {}  -- nome -> definição (tabela) ou Theme já construído
-- Temas embutidos: descobertos na pasta `themes/` da biblioteca, sem lista. Um tema é o arquivo
-- `themes/<nome>.lua` ou um pacote `themes/<nome>/theme.lua` (pasta com assets e módulos próprios).
local themesDir = base:gsub("%.", "/") .. "/themes"

-- Módulo do tema embutido `name` (relativo à raiz da biblioteca) ou nil. O nome é validado para não
-- sair da pasta.
local function builtinModule(name)
    if type(name) ~= "string" or not name:match("^[%w_%-]+$") then return nil end
    local fs = love and love.filesystem
    if not fs then return nil end
    if fs.getInfo(themesDir .. "/" .. name .. ".lua", "file") then return "themes." .. name end
    if fs.getInfo(themesDir .. "/" .. name .. "/theme.lua", "file") then return "themes." .. name .. ".theme" end
    return nil
end

local function loadBuiltin(name)
    local module = builtinModule(name)
    return module and require(base .. "." .. module)
end

--- Arquivos de `def.requires` (lista de caminhos) que não existem, ou nil. Pacotes com arte que não
--- pode ser redistribuída declaram `requires`; sem os arquivos o tema fica fora de `Theme.list()`.
---@param def any
---@return string[]|nil
function Theme.missingFiles(def)
    local fs = love and love.filesystem
    local list = type(def) == "table" and def.requires
    if not fs or type(list) ~= "table" then return nil end
    local missing
    for _, path in ipairs(list) do
        if not fs.getInfo(path) then missing = missing or {}; missing[#missing + 1] = path end
    end
    return missing
end

---------------------------------------------------------------------------
-- Registro
---------------------------------------------------------------------------

--- Nomes dos temas disponíveis em ordem alfabética: os embutidos (descobertos na pasta `themes/`)
--- e os registrados com `Theme.register`.
---@return string[]
function Theme.list()
    local names, seen = {}, {}
    local function add(name)
        if type(name) == "string" and not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    for name in pairs(registry) do add(name) end
    local fs = love and love.filesystem
    if fs then
        for _, item in ipairs(fs.getDirectoryItems(themesDir)) do
            local name = item:match("^(.+)%.lua$") or item
            if builtinModule(name) and not Theme.missingFiles(loadBuiltin(name)) then add(name) end
        end
    end
    table.sort(names)
    return names
end

--- Registra um tema por nome (definição ou Theme). Substitui um registro anterior.
---@param name string
---@param def GUI.ThemeDefinition|GUI.Theme
function Theme.register(name, def)
    assert(type(name) == "string", "register: nome deve ser string")
    assert(type(def) == "table", "register: definição deve ser tabela")
    registry[name] = def
end

--- Retorna o Theme registrado (ou nil) (os embutidos classic/dark/light são carregados sob demanda).
---@param name string
---@return GUI.Theme|nil
function Theme.find(name)
    local entry = registry[name]
    if entry == nil then
        entry = loadBuiltin(name)
        if entry == nil then return nil end
        -- antes de guardar no registro: um tema sem arquivos não pode aparecer em Theme.list
        local missing = Theme.missingFiles(entry)
        if missing then
            error(("tema '%s' exige arquivos ausentes: %s"):format(tostring(name), table.concat(missing, ", ")), 2)
        end
        registry[name] = entry
    end
    if getmetatable(entry) ~= Theme then
        entry = Theme.new(entry)
        registry[name] = entry
    end
    return entry
end

--- Aceita nome, definição ou Theme. Erro de uso (nome desconhecido) lança erro.
---@param t string|GUI.ThemeDefinition|GUI.Theme
---@return GUI.Theme
function Theme.resolve(t)
    if getmetatable(t) == Theme then return t --[[@as GUI.Theme]] end
    if type(t) == "string" then
        return assert(Theme.find(t), "tema desconhecido: " .. t)
    end
    assert(type(t) == "table", "tema deve ser nome, definição ou Theme")
    return Theme.new(t --[[@as GUI.ThemeDefinition]])
end

---------------------------------------------------------------------------
-- Construção
---------------------------------------------------------------------------

local function isColor(v)
    return type(v) == "table" and type(v[1]) == "number"
end

-- Fusão profunda de `over` sobre `under` (tabelas novas; cores são valores, não se fundem).
local function merge(under, over)
    local out = {}
    for k, v in pairs(under) do out[k] = v end
    for k, v in pairs(over) do
        local u = out[k]
        if type(v) == "table" and type(u) == "table" and not isColor(v) then
            out[k] = merge(u, v)
        else
            out[k] = v
        end
    end
    return out
end

local MAX_DEPTH = 16

local function flatten(def, depth)
    assert(depth < MAX_DEPTH, "extends: cadeia muito profunda ou cíclica")
    local parentDef = def.extends
    if parentDef == nil then return def end
    if type(parentDef) == "string" then
        parentDef = assert(registry[parentDef] or loadBuiltin(parentDef),
            "extends: tema desconhecido: " .. parentDef)
    end
    if getmetatable(parentDef) == Theme then parentDef = parentDef.def end
    local merged = merge(flatten(parentDef, depth + 1), def)
    merged.extends = nil
    return merged
end

---@param def GUI.ThemeDefinition
---@return GUI.Theme
function Theme.new(def)
    assert(type(def) == "table", "Theme.new: definição deve ser tabela")
    local flat = flatten(def, 0)
    return setmetatable({
        name = def.name or "custom",
        def = flat,
        colors = flat.colors or {},
        metrics = flat.metrics or {},
        styles = flat.styles or {},
        skins = flat.skins or {},
        _patches = {}, -- cache: especificação de skin -> NinePatch
        _images = {}, -- cache: caminho -> imagem (skins de um atlas compartilham a textura)
        _chains = {}, -- cache: nome do estilo -> lista de estilos (específico -> geral)
    }, Theme)
end

---------------------------------------------------------------------------
-- Consulta
---------------------------------------------------------------------------

--- Valor de um token (sem o "@"): cor ou métrica. nil se não existe.
---@param name string
---@return GUI.Color|number|nil
function Theme:token(name)
    local v = self.colors[name] --[[@as GUI.Color|number|nil]]
    if v == nil then v = self.metrics[name] end
    -- `heading` (cor de títulos) cai em `accent` quando o tema não define; temas em que o
    -- destaque é claro demais para texto (sproutlands) definem a própria.
    if v == nil and name == "heading" then v = self.colors.accent end
    return v
end

---@param name string
---@return GUI.Color|nil
function Theme:color(name) return self.colors[name] end
---@param name string
---@return number|nil
function Theme:metric(name) return self.metrics[name] end

--- Resolve "@token" para o valor do tema; outros valores passam como estão.
---@param v any
---@return any
function Theme:resolveValue(v)
    if type(v) == "string" and v:byte(1) == 64 then -- "@"
        local t = self:token(v:sub(2))
        if t == nil then error("token de tema inexistente: " .. v, 3) end
        return t
    end
    return v
end

--- Lista de estilos a consultar para `name`: o próprio, seus `extends`, e por fim `default`.
---@param name string
---@return GUI.StyleTable[]
function Theme:chain(name)
    name = name or "default"
    local chain = self._chains[name]
    if chain then return chain end
    chain = {}
    local seen = {}
    local cur = name
    while cur and not seen[cur] do
        seen[cur] = true
        local style = self.styles[cur]
        if style then chain[#chain + 1] = style end
        cur = style and style.extends or (cur ~= "default" and "default" or nil)
    end
    self._chains[name] = chain
    return chain
end

--- Propriedade `prop` do estilo `name` para o conjunto de estados ativos `states`
--- (lista ordenada por prioridade, ver Style.states). Em cada estilo da cadeia, as
--- variantes de estado vencem o valor base; o estilo mais específico vence o geral.
--- Retorna o valor já com tokens resolvidos, ou nil.
---@param name string
---@param prop string
---@param states string[]
---@return any
function Theme:get(name, prop, states)
    for _, style in ipairs(self:chain(name)) do
        if states then
            for i = 1, #states do
                local variant = style[states[i]]
                local v = variant and variant[prop]
                if v ~= nil then return self:resolveValue(v) end
            end
        end
        local v = style[prop]
        if v ~= nil then return self:resolveValue(v) end
    end
    return nil
end

--- Skin `name` para os estados ativos `states`: um NinePatch ou nil.
--- `skins[name]` mapeia estado -> { image, margins, region }; vale o primeiro estado ativo
--- (por prioridade) que tiver especificação, senão `normal`. Imagens são carregadas na
--- primeira vez e ficam em cache no tema (`clearSkinCache` as descarta).
---@param name string
---@param states string[]
---@return GUI.NinePatch|nil
function Theme:getSkin(name, states)
    local skin = name and self.skins[name]
    if not skin then return nil end
    local spec
    if states then
        -- combinação desativado + marcado (caixas de seleção): chave própria `disabledChecked`
        local disabled, checked
        for i = 1, #states do
            local s = states[i]
            if s == "disabled" then disabled = true elseif s == "checked" then checked = true end
        end
        if disabled and checked then spec = skin.disabledChecked end
        for i = 1, spec and 0 or #states do
            spec = skin[states[i]]
            if spec then break end
        end
    end
    spec = spec or skin.normal
    if not spec then return nil end
    local patch = self._patches[spec]
    if not patch then
        local key = spec.mask and (spec.image .. "#mask") or spec.image
        local image = self._images[key]
        if not image then
            image = Theme.loadImage(spec.image, spec.mask)
            self._images[key] = image
        end
        patch = NinePatch.new(image, spec.margins or 0, { region = spec.region })
        self._patches[spec] = patch
    end
    return patch
end

function Theme:clearSkinCache()
    self._patches = {}
    self._images = {}
end

--- Carregador de imagens das skins (substituível, p.ex. em testes). Com `mask`, a imagem é
--- tratada como máscara: a luminância de cada pixel vira o alfa (fundo preto = transparente) e
--- o RGB é mantido (artes em tons de cinza sobre preto, como as do CS2D).
---@param path string
---@param mask? boolean
---@return love.Image
function Theme.loadImage(path, mask)
    local img
    if mask then
        local data = love.image.newImageData(path)
        data:mapPixel(function(_, _, r, g, b)
            return r, g, b, math.max(r, g, b)
        end)
        img = love.graphics.newImage(data)
    else
        img = love.graphics.newImage(path)
    end
    img:setFilter("nearest", "nearest")
    return img
end

Theme.isState = isState

return Theme
