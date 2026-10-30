-- Lexer de JSON (aceita comentários `//` e `/* */`, como JSONC). Chaves de objeto (string
-- seguida de ":") recebem o tipo "property". Estado entre linhas: "c" (comentário de bloco).
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push = Syntax.push

local M = { name = "json", comment = "//" }

function M.indentAfter(line)
    return line:find("[%[{]$") ~= nil
end

---@param line string
---@param state string|nil
function M.tokenize(line, state)
    local toks = {}
    local i, len = 1, #line

    if state == "c" then
        local _, e = line:find("*/", 1, true)
        if not e then
            if len > 0 then push(toks, 1, len, "comment") end
            return toks, "c"
        end
        push(toks, 1, e, "comment")
        i = e + 1
    end

    while i <= len do
        local c = line:sub(i, i)
        local c2 = line:sub(i + 1, i + 1)
        if c:find("%s") then
            i = select(2, line:find("^%s+", i)) + 1
        elseif c == "/" and c2 == "/" then
            push(toks, i, len, "comment")
            i = len + 1
        elseif c == "/" and c2 == "*" then
            local _, e = line:find("*/", i + 2, true)
            if not e then
                push(toks, i, len, "comment")
                return toks, "c"
            end
            push(toks, i, e, "comment")
            i = e + 1
        elseif c == '"' then
            local j = i + 1
            while j <= len do
                local d = line:sub(j, j)
                if d == "\\" then j = j + 2
                elseif d == '"' then break
                else j = j + 1 end
            end
            local e = math.min(j, len)
            push(toks, i, e, line:find("^%s*:", e + 1) and "property" or "string")
            i = e + 1
        elseif c == "-" or c:find("%d") then
            local _, e = line:find("^%-?%d+%.?%d*[eE]?[+-]?%d*", i)
            if e then
                push(toks, i, e, "number")
                i = e + 1
            else
                i = i + 1
            end
        elseif c:find("%a") then
            local _, e = line:find("^%a+", i)
            local word = line:sub(i, e)
            if word == "true" or word == "false" or word == "null" then push(toks, i, e, "constant") end
            i = e + 1
        else
            i = i + 1
        end
    end
    return toks, nil
end

return M
