-- Lexer de XML/HTML. Estado entre linhas: "comment", "cdata", "meta" (<? ?> e <! >), "tag"
-- (dentro de uma tag aberta), "attrD"/"attrS" (valor de atributo entre aspas duplas/simples).
-- Não trata o conteúdo de <script>/<style> de HTML como outra linguagem.
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push = Syntax.push

local M = { name = "xml", comment = nil }

function M.indentAfter(line)
    -- tag de abertura sem fechamento na mesma linha: <a> ou <a b="c">, mas não <a/> nem </a>
    return line:find("^<[%a_:][^>]*[^/]>$") ~= nil or line:find("^<[%a_:]>$") ~= nil
end

-- Procura `closer` (texto literal) a partir de `i`. Empurra o trecho como `kind` e devolve
-- (nova posição, estado) — estado = `stay` enquanto o fecho não aparece.
local function untilClose(toks, line, i, closer, kind, stay)
    local _, e = line:find(closer, i, true)
    if not e then
        if i <= #line then push(toks, i, #line, kind) end
        return #line + 1, stay
    end
    push(toks, i, e, kind)
    return e + 1, nil
end

---@param line string
---@param state string|nil
function M.tokenize(line, state)
    local toks = {}
    local i, len = 1, #line

    while i <= len do
        if state == "comment" then
            i, state = untilClose(toks, line, i, "-->", "comment", "comment")
        elseif state == "cdata" then
            i, state = untilClose(toks, line, i, "]]>", "string", "cdata")
        elseif state == "meta" then
            local _, e = line:find("[?]?>", i)
            if not e then
                push(toks, i, len, "meta")
                return toks, "meta"
            end
            push(toks, i, e, "meta")
            i, state = e + 1, nil
        elseif state == "attrD" or state == "attrS" then
            local quote = state == "attrD" and '"' or "'"
            local s = line:find(quote, i, true)
            if not s then
                push(toks, i, len, "string")
                return toks, state
            end
            push(toks, i, s, "string")
            i, state = s + 1, "tag"
        elseif state == "tag" then
            local c = line:sub(i, i)
            if c:find("%s") then
                i = select(2, line:find("^%s+", i)) + 1
            elseif c == ">" then
                push(toks, i, i, "punct")
                i, state = i + 1, nil
            elseif c == "/" or c == "?" then
                local _, e = line:find("^[/?]>", i)
                push(toks, i, e or i, "punct")
                if e then state = nil end
                i = (e or i) + 1
            elseif c == "=" then
                push(toks, i, i, "punct")
                i = i + 1
            elseif c == '"' or c == "'" then
                push(toks, i, i, "string")
                i, state = i + 1, c == '"' and "attrD" or "attrS"
            else
                local _, e = line:find("^[^%s=>/\"']+", i)
                if e then
                    push(toks, i, e, "attr")
                    i = e + 1
                else
                    i = i + 1
                end
            end
        else -- texto
            local c = line:sub(i, i)
            if c == "<" then
                if line:find("^<!%-%-", i) then
                    push(toks, i, i + 3, "comment")
                    i, state = untilClose(toks, line, i + 4, "-->", "comment", "comment")
                elseif line:find("^<!%[CDATA%[", i) then
                    push(toks, i, i + 8, "punct")
                    i, state = untilClose(toks, line, i + 9, "]]>", "string", "cdata")
                elseif line:find("^<[?!]", i) then
                    local _, e = line:find("[?]?>", i)
                    if not e then
                        push(toks, i, len, "meta")
                        return toks, "meta"
                    end
                    push(toks, i, e, "meta")
                    i = e + 1
                else
                    local _, pe = line:find("^</?", i)
                    local _, ne = line:find("^[%a_:][%w_:%.%-]*", pe + 1)
                    if ne then
                        push(toks, i, pe, "punct")
                        push(toks, pe + 1, ne, "tag")
                        i, state = ne + 1, "tag"
                    else
                        i = i + 1
                    end
                end
            elseif c == "&" then
                local _, e = line:find("^&[%w#]+;", i)
                if e then
                    push(toks, i, e, "escape")
                    i = e + 1
                else
                    i = i + 1
                end
            else
                local e = line:find("[<&]", i + 1) -- texto corrido: cor padrão
                i = e or len + 1
            end
        end
    end
    return toks, state
end

return M
