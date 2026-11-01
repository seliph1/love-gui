--- Fonts (with a shared cache) and text measurement.
--- The same cache must be used by widgets and by third-party/input.lua (InputField),
--- which receives the font via field:setFont(font).
---Shared font cache.
---@class GUI.TextCache
---@field cache table<string, love.Font>
---@field gfx table
local Text = {}
Text.__index = Text

--- gfx: table with newFont (love.graphics by default).
---@param gfx? table  # default love.graphics
---@return GUI.TextCache
function Text.new(gfx)
    return setmetatable({ gfx = gfx or love.graphics, cache = {} }, Text)
end

--- Font of size `size` (and file `path`, optional). Reuses instances.
---@param size number
---@param path? string
---@return love.Font
function Text:getFont(size, path)
    local key = path and (path .. "@" .. size) or size
    local font = self.cache[key]
    if not font then
        if path then
            font = self.gfx.newFont(path, size)
        else
            font = self.gfx.newFont(size)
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
end

return Text
