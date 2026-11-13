--- Fonts (with a shared cache) and text measurement.
--- The same cache must be used by widgets and by third-party/input.lua (InputField),
--- which receives the font via field:setFont(font).
local getLibrary = require(((...):gsub("render%.text$", "core.library")))

---Shared font cache.
---@class GUI.TextCache
---@field cache table<any, love.Font>
---@field byPath table<string, table<number, love.Font>>
---@field byPathNoFb? table<string, table<number, love.Font>>
---@field gfx table
---@field fallbacks (string|love.Font)[]|nil
local Text = {}
Text.__index = Text

local unpack = table.unpack or unpack

--- Normalizes fallback arguments into a list of strings or Font objects.
--- Returns nil (use default fallbacks) or a table of fallbacks (empty table means no fallbacks).
---@param ... any
---@return (string|love.Font)[]|nil
function Text.normalizeFallbacks(...)
    local n = select("#", ...)
    if n == 0 then return nil end
    local first = ...
    if n == 1 then
        if first == false then return {} end
        if first == nil then return nil end
        if type(first) == "table" and first[1] ~= nil then
            local list = {}
            for i = 1, #first do
                if first[i] then list[#list + 1] = first[i] end
            end
            return list
        end
        return { first }
    end
    local list = {}
    for i = 1, n do
        local arg = select(i, ...)
        if arg then list[#list + 1] = arg end
    end
    return list
end

--- gfx: table with newFont (love.graphics by default).
---@param gfx? table  # default love.graphics
---@param defaultFallbacks? any
---@return GUI.TextCache
function Text.new(gfx, defaultFallbacks)
    local fb = defaultFallbacks ~= nil and Text.normalizeFallbacks(defaultFallbacks) or nil
    return setmetatable({ gfx = gfx or love.graphics, cache = {}, byPath = {}, fallbacks = fb }, Text)
end

--- Sets default font fallbacks for this cache.
---@param ... any
---@return self
function Text:setFallbacks(...)
    self.fallbacks = Text.normalizeFallbacks(...)
    self:clear()
    return self
end

--- Returns default font fallbacks for this cache.
---@return (string|love.Font)[]|nil
function Text:getFallbacks()
    return self.fallbacks
end

--- Font of size `size` (and file `path`, optional). Reuses instances.
--- Supports optional `fallbacks` (file path, Font object, or table/varargs of them; `false` disables fallbacks).
---@param size number
---@param path? string
---@param fallbacks? string|love.Font|(string|love.Font)[]|false
---@return love.Font
function Text:getFont(size, path, fallbacks)
    local fbList
    if fallbacks == nil then
        fbList = self.fallbacks
        if fbList == nil then
            local G = getLibrary()
            if G and G.getFontFallbacks then
                fbList = G.getFontFallbacks()
            end
        end
        if fbList ~= self._lastDefaultFallbacks then
            self._lastDefaultFallbacks = fbList
            self.byPath = {}
        end
        local byPath = self.byPath
        if not byPath then
            byPath = {}
            self.byPath = byPath
        end
        local pKey = path or ""
        local bySize = byPath[pKey]
        if not bySize then
            bySize = {}
            byPath[pKey] = bySize
        end
        local font = bySize[size]
        if font then return font end

        if path then
            font = self.gfx.newFont(path, size)
        else
            font = self.gfx.newFont(size)
        end
        if fbList and #fbList > 0 and font and font.setFallbacks then
            local fbFonts = {}
            for i = 1, #fbList do
                local item = fbList[i]
                local fbFont = (type(item) == "string") and self:getFont(size, item, false) or item
                if fbFont then fbFonts[#fbFonts + 1] = fbFont end
            end
            if #fbFonts > 0 then
                pcall(font.setFallbacks, font, unpack(fbFonts))
            end
        end
        bySize[size] = font
        return font
    end

    fbList = Text.normalizeFallbacks(fallbacks)
    if not fbList or #fbList == 0 then
        local byPathNoFb = self.byPathNoFb
        if not byPathNoFb then
            byPathNoFb = {}
            self.byPathNoFb = byPathNoFb
        end
        local pKey = path or ""
        local bySize = byPathNoFb[pKey]
        if not bySize then
            bySize = {}
            byPathNoFb[pKey] = bySize
        end
        local font = bySize[size]
        if font then return font end

        if path then
            font = self.gfx.newFont(path, size)
        else
            font = self.gfx.newFont(size)
        end
        bySize[size] = font
        return font
    end

    local baseKey = path and (path .. "@" .. size) or size
    local key = baseKey
    local parts = {}
    for i = 1, #fbList do
        local item = fbList[i]
        parts[i] = type(item) == "string" and item or tostring(item)
    end
    key = baseKey .. "::fb:" .. table.concat(parts, "|")

    local font = self.cache[key]
    if not font then
        if path then
            font = self.gfx.newFont(path, size)
        else
            font = self.gfx.newFont(size)
        end

        if fbList and #fbList > 0 and font and font.setFallbacks then
            local fbFonts = {}
            for i = 1, #fbList do
                local item = fbList[i]
                local fbFont
                if type(item) == "string" then
                    fbFont = self:getFont(size, item, false)
                else
                    fbFont = item
                end
                if fbFont then
                    fbFonts[#fbFonts + 1] = fbFont
                end
            end
            if #fbFonts > 0 then
                pcall(font.setFallbacks, font, unpack(fbFonts))
            end
        end

        self.cache[key] = font
    end
    return font
end

--- width, height of a line.
---@param font love.Font
---@param str string
---@return number w
---@return number h
function Text.measure(font, str)
    return font:getWidth(str), font:getHeight()
end

--- width, height of the text wrapped into lines of at most `limit` width.
---@param font love.Font
---@param str string
---@param limit number
---@return number w
---@return number h
function Text.measureWrapped(font, str, limit)
    local w, lines = font:getWrap(str, limit)
    return w, #lines * font:getHeight() * font:getLineHeight()
end

--- Frees the cached fonts.
function Text:clear()
    for key, font in pairs(self.cache) do
        if font.release then font:release() end
        self.cache[key] = nil
    end
    if self.byPath then
        for _, bySize in pairs(self.byPath) do
            for _, font in pairs(bySize) do
                if font.release then font:release() end
            end
        end
    end
    if self.byPathNoFb then
        for _, bySize in pairs(self.byPathNoFb) do
            for _, font in pairs(bySize) do
                if font.release then font:release() end
            end
        end
    end
    self.byPath = {}
    self.byPathNoFb = {}
end

return Text
