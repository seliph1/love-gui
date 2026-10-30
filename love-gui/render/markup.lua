--- Parser de marcação de texto (BBCode reduzido: só cor).
---   [color=#f80]texto[/color]   #rgb, #rrggbb, #rrggbbaa ou nome ("red", "green"...)
---   [[                          colchete literal "["
--- Tags desconhecidas ou mal fechadas ficam como texto literal; [/color] sem abertura é ignorado
--- como literal também. Sem dependência do LÖVE.
---Parser de marcação de texto (BBCode reduzido: só cor).
---@class GUI.MarkupSegment
---@field text string
---@field color GUI.Color|nil

local Markup = {}

local NAMED = {
    white = { 1, 1, 1 }, black = { 0, 0, 0 }, red = { 1, 0.27, 0.27 }, green = { 0.3, 0.85, 0.3 },
    blue = { 0.35, 0.55, 1 }, yellow = { 1, 0.9, 0.3 }, orange = { 1, 0.6, 0.2 },
    cyan = { 0.3, 0.9, 0.9 }, magenta = { 0.9, 0.35, 0.9 }, gray = { 0.6, 0.6, 0.6 },
    grey = { 0.6, 0.6, 0.6 }, purple = { 0.6, 0.4, 0.9 }, pink = { 1, 0.6, 0.8 },
}

--- "#f80" | "#ff8800" | "#ff880080" | "red" -> { r, g, b, a } (0..1) ou nil.
---@param s string
---@return GUI.Color|nil
function Markup.parseColor(s)
    s = s:lower():match("^%s*(.-)%s*$")
    local named = NAMED[s]
    if named then return { named[1], named[2], named[3], 1 } end
    local hex = s:match("^#(%x+)$")
    if not hex then return nil end
    if #hex == 3 then hex = hex:gsub(".", "%0%0") end
    if #hex == 6 then hex = hex .. "ff" end
    if #hex ~= 8 then return nil end
    local c = {}
    for i = 1, 4 do c[i] = tonumber(hex:sub(i * 2 - 1, i * 2), 16) / 255 end
    return c
end

--- Devolve a lista de trechos { text = "...", color = {..} | nil } (nil = cor padrão) e o texto
--- puro (sem tags), usado para medição.
---@param str string
---@return GUI.MarkupSegment[] segments
---@return string plain  # texto sem as tags
function Markup.parse(str)
    local segs, stack, buf = {}, {}, {}
    local function flush()
        if #buf > 0 then
            segs[#segs + 1] = { text = table.concat(buf), color = stack[#stack] }
            buf = {}
        end
    end
    local i, n = 1, #str
    while i <= n do
        local lb = str:find("[", i, true)
        if not lb then buf[#buf + 1] = str:sub(i); break end
        if lb > i then buf[#buf + 1] = str:sub(i, lb - 1) end
        if str:sub(lb, lb + 1) == "[[" then
            buf[#buf + 1] = "["
            i = lb + 2
        else
            local rb = str:find("]", lb, true)
            local tag = rb and str:sub(lb + 1, rb - 1)
            local color = tag and tag:match("^color=(.+)$")
            if color and Markup.parseColor(color) then
                flush()
                stack[#stack + 1] = Markup.parseColor(color)
                i = rb + 1
            elseif tag == "/color" and #stack > 0 then
                flush()
                stack[#stack] = nil
                i = rb + 1
            else
                buf[#buf + 1] = "["
                i = lb + 1
            end
        end
    end
    flush()
    local plain = {}
    for _, s in ipairs(segs) do plain[#plain + 1] = s.text end
    return segs, table.concat(plain)
end

--- Converte trechos na tabela colorida do LÖVE { cor, "txt", cor, "txt" }; `default` colore
--- os trechos sem cor própria.
---@param segs GUI.MarkupSegment[]
---@param default GUI.Color
---@return table  # formato de `love.graphics.print` com cores
function Markup.toColored(segs, default)
    local out = {}
    for _, s in ipairs(segs) do
        out[#out + 1] = s.color or default
        out[#out + 1] = s.text
    end
    if #out == 0 then out[1] = default; out[2] = "" end
    return out
end

return Markup
