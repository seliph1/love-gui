-- Icons: fixed-size sprite atlases, resolved by name.
--   Icons.has("accept_button")      -- existe?
--   Icons.size("accept_button")     -- side of the icon in the atlas (16)
--   r:icon("accept_button", x, y [, size [, color]])   -- draws (Renderer)
-- Reference: "name" searches the sets in `Icons.order`; "set:name" picks the set.
-- Built-in sets: "fatcow" (Farm-Fresh, CC BY 3.0 — see CREDITS.md), "food", and "flat-x" / "flat" (the
-- Kenney "Mobile Controls" flat icons, CC0, 96 / 48 px, for touch controls and game UI). A bare name searches the sets in
-- order, so a name that FatCow also has (e.g. "star") finds FatCow first: write "flat-x:star" to pick the flat one.
-- `Icons.register(name, { index = table | "module", image = "path.png", filter = "linear" })` adds others;
-- the index has the format of assets/icons/*.lua (`size`, `icons = { name = { x, y } }`); `filter` ("nearest" by default,
-- "linear" for icons that are drawn at other sizes) can be given there or in the index.
-- Texture and quads are cached per Renderer (`Renderer.iconCache`); the index is loaded on demand.
local base = (...):gsub("%.render%.icons$", "")
local dir = base:gsub("%.", "/") .. "/assets/icons/"

---@class GUI.IconSet
---@field name string
---@field image string                 # PNG path (love.filesystem)
---@field size integer                 # side of each icon in the atlas
---@field width integer
---@field height integer
---@field icons table<string, integer[]>
---@field filter "nearest"|"linear"    # texture filter (default "nearest")

---@class GUI.Icons
---@field order string[]               # search order for names without a set
local Icons = { order = { "fatcow", "food", "flat-x", "flat" } }

---@type table<string, { index: table|string, image: string, filter?: "nearest"|"linear" }>
local registry = {
    fatcow = { index = base .. ".assets.icons.fatcow", image = dir .. "fatcow.png" },
    food = { index = base .. ".assets.icons.food", image = dir .. "food.png" },
    ["flat-x"] = { index = base .. ".assets.icons.flat-x", image = dir .. "flat-x.png" },
    ["flat"] = { index = base .. ".assets.icons.flat", image = dir .. "flat.png" },
}
---@type table<string, GUI.IconSet>
local loaded = {}
local resolvedCache = {}

---@param name string
---@param def { index: table|string, image: string, filter?: "nearest"|"linear" }
function Icons.register(name, def)
    assert(type(name) == "string" and name ~= "", "Icons.register: invalid name")
    assert(def and def.index and def.image, "Icons.register: index and image are required")
    registry[name] = def
    loaded[name] = nil
    resolvedCache = {}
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
    ---@type any
    local idx = def.index
    if type(idx) == "string" then idx = require(idx) end
    set = { name = name, image = def.image, size = idx.size, width = idx.width, height = idx.height,
        icons = idx.icons, filter = def.filter or idx.filter or "nearest" }
    loaded[name] = set
    return set
end

--- Resolves a reference. Returns the set, the `{ x, y }` position and the canonical name (`set:name`).
---@param ref any
---@return GUI.IconSet|nil set
---@return integer[]|nil pos
---@return string|nil key
function Icons.resolve(ref)
    if type(ref) ~= "string" or ref == "" then return nil end
    local cached = resolvedCache[ref]
    if cached ~= nil then
        if cached == false then return nil end
        return cached[1], cached[2], cached[3]
    end

    local setName, name = ref:match("^([^:]+):(.+)$")
    if setName then
        local set = Icons.getSet(setName)
        local pos = set and set.icons[name]
        if pos then
            local key = setName .. ":" .. name
            resolvedCache[ref] = { set, pos, key }
            return set, pos, key
        end
        resolvedCache[ref] = false
        return nil
    end
    for _, n in ipairs(Icons.order) do
        local set = Icons.getSet(n)
        local pos = set and set.icons[ref]
        if pos then
            local key = n .. ":" .. ref
            resolvedCache[ref] = { set, pos, key }
            return set, pos, key
        end
    end
    resolvedCache[ref] = false
    return nil
end

---@param ref any
---@return boolean
function Icons.has(ref)
    return Icons.resolve(ref) ~= nil
end

--- Side of the icon in the atlas (0 if it does not exist).
---@param ref any
---@return integer
function Icons.size(ref)
    local set = Icons.resolve(ref)
    return set and set.size or 0
end

--- Texture and quad of an icon for the given `gfx` (cached in `cache`, a Renderer table).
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
        if img.setFilter then img:setFilter(set.filter, set.filter) end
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
