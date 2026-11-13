-- Theme: colors, metrics and per-component styles, with inheritance between themes.
--
-- Definition format (Lua table, see themes/classic.lua):
--   {
--     name    = "dark",
--     extends = "classic",          -- optional: registered name or Theme; merges on top
--     colors  = { surface = {r,g,b[,a]}, ... },
--     metrics = { padding = 6, radius = 3, fontSize = 14, ... },
--     styles  = {
--       default = { bg = "@surface", fg = "@text" },          -- base of all styles
--       button  = { bg = "@button", hover = { bg = "@buttonHover" } },
--     },
--   }
--
-- Tokens: a string value "@name" is replaced by colors[name] or, if absent,
-- by metrics[name]. So a derived theme only swaps `colors` and the inherited styles
-- adapt.
--
--- Styles: each entry of `styles` is a set of properties (bg, fg, borderColor,
--- borderWidth, radius, padding, fontSize, fontPath, ...; the vocabulary is open) plus
--- state sub-tables (`hover`, `pressed`, `checked`, `focused`, `disabled`).
--- `extends = "other"` on a style inherits from another style; without it, it inherits from `default`.
--- Resolution for an element (instance > theme, states) is in render/style.lua.
---Theme: colors, metrics and per-component styles, with inheritance between themes.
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
---@field _baseCache table<string, table<string, any>>
---@field _stateCache table<string, table<string, any>>
---@field STATES string[]
local Theme = {}
Theme.__index = Theme

-- Reserved state names, from highest to lowest priority.
Theme.STATES = { "disabled", "pressed", "checked", "focused", "hover" }
local isState = {}
for _, s in ipairs(Theme.STATES) do isState[s] = true end

local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.render$", "")

local NinePatch = require(prefix .. ".ninepatch")

local registry = {}  -- name -> definition (table) or an already-built Theme
-- Built-in themes: discovered in the library's `themes/` folder, with no list. A theme is the file
-- `themes/<name>.lua` or a package `themes/<name>/theme.lua` (a folder with its own assets and modules).
local themesDir = base:gsub("%.", "/") .. "/themes"

-- Module of the built-in theme `name` (relative to the library root) or nil. The name is validated so it does not
-- leave the folder.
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

--- Files of `def.requires` (list of paths) that do not exist, or nil. Packages with art that cannot
--- be redistributed declare `requires`; without the files the theme stays out of `Theme.list()`.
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

--- Names of the available themes in alphabetical order: the built-in ones (discovered in the `themes/` folder)
--- and those registered with `Theme.register`.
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

--- Registers a theme by name (definition or Theme). Replaces a previous registration.
---@param name string
---@param def GUI.ThemeDefinition|GUI.Theme
function Theme.register(name, def)
    assert(type(name) == "string", "register: name must be a string")
    assert(type(def) == "table", "register: definition must be a table")
    registry[name] = def
end

--- Returns the registered Theme (or nil) (the built-in classic/dark/light are loaded on demand).
---@param name string
---@return GUI.Theme|nil
function Theme.find(name)
    local entry = registry[name]
    if entry == nil then
        entry = loadBuiltin(name)
        if entry == nil then return nil end
        -- before storing in the registry: a theme without its files must not appear in Theme.list
        local missing = Theme.missingFiles(entry)
        if missing then
            error(("theme '%s' requires missing files: %s"):format(tostring(name), table.concat(missing, ", ")), 2)
        end
        registry[name] = entry
    end
    if getmetatable(entry) ~= Theme then
        entry = Theme.new(entry)
        registry[name] = entry
    end
    return entry
end

--- Accepts a name, definition or Theme. A usage error (unknown name) raises an error.
---@param t string|GUI.ThemeDefinition|GUI.Theme
---@return GUI.Theme
function Theme.resolve(t)
    if getmetatable(t) == Theme then return t --[[@as GUI.Theme]] end
    if type(t) == "string" then
        return assert(Theme.find(t), "unknown theme: " .. t)
    end
    assert(type(t) == "table", "theme must be a name, a definition or a Theme")
    return Theme.new(t --[[@as GUI.ThemeDefinition]])
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

local function isColor(v)
    return type(v) == "table" and type(v[1]) == "number"
end

-- Deep merge of `over` onto `under` (new tables; colors are values, they are not merged).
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
    assert(depth < MAX_DEPTH, "extends: chain too deep or cyclic")
    local parentDef = def.extends
    if parentDef == nil then return def end
    if type(parentDef) == "string" then
        parentDef = assert(registry[parentDef] or loadBuiltin(parentDef),
            "extends: unknown theme: " .. parentDef)
    end
    if getmetatable(parentDef) == Theme then parentDef = parentDef.def end
    local merged = merge(flatten(parentDef, depth + 1), def)
    merged.extends = nil
    return merged
end

---@param def GUI.ThemeDefinition
---@return GUI.Theme
function Theme.new(def)
    assert(type(def) == "table", "Theme.new: definition must be a table")
    local flat = flatten(def, 0)
    return setmetatable({
        name = def.name or "custom",
        def = flat,
        colors = flat.colors or {},
        metrics = flat.metrics or {},
        styles = flat.styles or {},
        skins = flat.skins or {},
        _patches = {}, -- cache: skin spec -> NinePatch
        _images = {}, -- cache: path -> image (skins from a shared atlas share the texture)
        _chains = {}, -- cache: style name -> list of styles (specific -> general)
        _baseCache = {}, -- cache: style name -> { prop -> resolved value or NONE }
        _stateCache = {}, -- cache: style name -> { singleState -> { prop -> resolved value or NONE } }
    }, Theme)
end

---------------------------------------------------------------------------
-- Consulta
---------------------------------------------------------------------------

local NONE = {}       -- sentinel for nil in _baseCache
local tokenNames = {} -- cache: "@token" -> "token"
local TOKEN_PREFIX_BYTE = string.byte("@")

--- Value of a token (without the "@"): color or metric. nil if it does not exist.
---@param name string
---@return GUI.Color|number|nil
function Theme:token(name)
    local v = self.colors[name] --[[@as GUI.Color|number|nil]]
    if v == nil then v = self.metrics[name] end
    -- `heading` (headings color) falls back to `accent` when the theme does not define it; themes where the
    -- accent is too light for text define their own.
    if v == nil and name == "heading" then v = self.colors.accent end
    return v
end

---@param name string
---@return GUI.Color|nil
function Theme:color(name) return self.colors[name] end
---@param name string
---@return number|nil
function Theme:metric(name) return self.metrics[name] end

--- Resolves "@token" to the theme's value; other values pass through as they are.
---@param v any
---@return any
function Theme:resolveValue(v)
    if type(v) == "string" and v:byte(1) == TOKEN_PREFIX_BYTE then
        local name = tokenNames[v]
        if not name then
            name = v:sub(2)
            tokenNames[v] = name
        end
        local t = self:token(name)
        if t == nil then error("nonexistent theme token: " .. v, 3) end
        return t
    end
    return v
end

--- List of styles to consult for `name`: itself, its `extends`, and finally `default`.
---@param name? string
---@return GUI.StyleTable[]
function Theme:chain(name)
    name = name or "default"
    local chain = self._chains[name]
    if chain then return chain end
    chain = {}
    local seen = {}
    ---@type string?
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

--- Property `prop` of style `name` for the set of active states `states`
--- (list ordered by priority, see Style.states). In each style of the chain, the
--- state variants beat the base value; the most specific style beats the general one.
--- Returns the value with tokens already resolved, or nil.
---@param name? string
---@param prop string
---@param states? string[]
---@return any
function Theme:get(name, prop, states)
    if not states or #states == 0 then
        local key = name or "default"
        local byProp = self._baseCache[key]
        if not byProp then
            byProp = {}
            self._baseCache[key] = byProp
        else
            local cached = byProp[prop]
            if cached ~= nil then
                if cached == NONE then return nil end
                return cached
            end
        end
        local chain = self:chain(key)
        for k = 1, #chain do
            local v = chain[k][prop]
            if v ~= nil then
                local res = self:resolveValue(v)
                byProp[prop] = res
                return res
            end
        end
        byProp[prop] = NONE
        return nil
    end
    local nstates = #states
    if nstates == 1 then
        local key = name or "default"
        local st = states[1]
        local byStyle = self._stateCache[key]
        if not byStyle then
            byStyle = {}
            self._stateCache[key] = byStyle
        end
        local byProp = byStyle[st]
        if not byProp then
            byProp = {}
            byStyle[st] = byProp
        else
            local cached = byProp[prop]
            if cached ~= nil then
                if cached == NONE then return nil end
                return cached
            end
        end
        local chain = self:chain(key)
        for k = 1, #chain do
            local style = chain[k]
            local variant = style[st]
            local v = variant and variant[prop]
            if v ~= nil then
                local res = self:resolveValue(v)
                byProp[prop] = res
                return res
            end
            v = style[prop]
            if v ~= nil then
                local res = self:resolveValue(v)
                byProp[prop] = res
                return res
            end
        end
        byProp[prop] = NONE
        return nil
    end
    local chain = self:chain(name)
    for k = 1, #chain do
        local style = chain[k]
        for i = 1, nstates do
            local variant = style[states[i]]
            local v = variant and variant[prop]
            if v ~= nil then return self:resolveValue(v) end
        end
        local v = style[prop]
        if v ~= nil then return self:resolveValue(v) end
    end
    return nil
end

--- Skin `name` for the active states `states`: a NinePatch or nil.
--- `skins[name]` maps state -> { image, margins, region }; the first active state wins
--- (by priority) that has a spec, otherwise `normal`. Images are loaded the
--- first time and cached in the theme (`clearSkinCache` discards them).
---@param name string
---@param states string[]
---@return GUI.NinePatch|nil
function Theme:getSkin(name, states)
    local skin = name and self.skins[name]
    if not skin then return nil end
    local spec
    if states then
        -- disabled + checked combination (checkboxes): its own key `disabledChecked`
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
        patch = NinePatch.new(image, spec.margins or 0, { region = spec.region, tile = spec.tile, wrap = spec.wrap })
        self._patches[spec] = patch
    end
    return patch
end

function Theme:clearSkinCache()
    self._patches = {}
    self._images = {}
end

--- Skin image loader (replaceable, e.g. in tests). With `mask`, the image is
--- treated as a mask: each pixel's luminance becomes the alpha (black background = transparent) and
--- the RGB is kept (grayscale-on-black art, like CS2D's).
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
