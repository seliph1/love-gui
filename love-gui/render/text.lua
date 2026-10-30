--- Fontes (com cache compartilhado) e medição de texto.
--- O mesmo cache deve ser usado por widgets e por third-party/input.lua (InputField),
--- que recebe a fonte via field:setFont(font).
---Cache compartilhado de fontes.
---@class GUI.TextCache
---@field cache table<string, love.Font>
---@field gfx table
local Text = {}
Text.__index = Text

--- gfx: tabela com newFont (love.graphics por padrão).
---@param gfx? table  # padrão love.graphics
---@return GUI.TextCache
function Text.new(gfx)
    return setmetatable({ gfx = gfx or love.graphics, cache = {} }, Text)
end

--- Fonte do tamanho `size` (e arquivo `path`, opcional). Reutiliza instâncias.
---@param size number
---@param path? string
---@return love.Font
function Text:getFont(size, path)
    local key = (path or "") .. "@" .. size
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

--- largura, altura de uma linha.
---@param font love.Font
---@param str string
---@return number w
---@return number h
function Text.measure(font, str)
    return font:getWidth(str), font:getHeight()
end

--- largura, altura do texto quebrado em linhas com no máximo `limit` de largura.
---@param font love.Font
---@param str string
---@param limit number
---@return number w
---@return number h
function Text.measureWrapped(font, str, limit)
    local w, lines = font:getWrap(str, limit)
    return w, #lines * font:getHeight() * font:getLineHeight()
end

--- Libera as fontes do cache.
function Text:clear()
    for key, font in pairs(self.cache) do
        if font.release then font:release() end
        self.cache[key] = nil
    end
end

return Text
