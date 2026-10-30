-- Lexer de BBCode: [b]texto[/b], [url=https://x]link[/url], [color=#ff0000], [img w=32 h=32]...
-- Sem estado entre linhas. Um "[" que não forma uma tag válida (ex.: "[1]") é texto comum.
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push = Syntax.push

local M = { name = "bbcode" }

-- Valor de atributo a partir de `i`: entre aspas ou até espaço/"]". Devolve o fim ou nil.
local function pushValue(toks, line, i)
    local q = line:sub(i, i)
    if q == '"' or q == "'" then
        local close = line:find(q, i + 1, true)
        local e = close or #line
        push(toks, i, e, "string")
        return e
    end
    local _, e = line:find("^[^%s%]]+", i)
    if not e then return nil end
    push(toks, i, e, line:sub(i, e):find("^#%x+$") and "number" or "string")
    return e
end

---@param line string
function M.tokenize(line)
    local toks = {}
    local i, len = 1, #line
    while i <= len do
        local open = line:find("[", i, true)
        if not open then break end
        local slash, name = line:match("^%[(/?)([%a%*][%w_%*]*)", open)
        local after = name and open + 1 + #slash + #name -- primeiro byte depois do nome
        local nextc = after and line:sub(after, after)
        if name and (nextc == "]" or nextc == "=" or nextc:find("^%s") or nextc == "") then
            push(toks, open, open + #slash, "punct")
            push(toks, open + 1 + #slash, after - 1, "tag")
            local p = after
            -- [tag=valor] e [tag attr=valor ...]
            while p <= len do
                local c = line:sub(p, p)
                if c == "]" then
                    push(toks, p, p, "punct")
                    p = p + 1
                    break
                elseif c:find("%s") then
                    p = select(2, line:find("^%s+", p)) + 1
                elseif c == "=" then
                    push(toks, p, p, "punct")
                    p = (pushValue(toks, line, p + 1) or p) + 1
                else
                    local _, e = line:find("^[^%s=%]]+", p)
                    push(toks, p, e, "attr")
                    p = e + 1
                end
            end
            i = p
        else
            i = open + 1
        end
    end
    return toks, nil
end

return M
