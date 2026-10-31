-- JavaScript lexer (approximate ES2022). State between lines: "c" (block comment) or
-- "t" (template string with backticks). It does not interpret `${...}` inside the template (it stays a string).
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push, set = Syntax.push, Syntax.set

local KEYWORDS = set { "async", "await", "break", "case", "catch", "class", "const", "continue",
    "debugger", "default", "delete", "do", "else", "export", "extends", "finally", "for", "from",
    "function", "get", "if", "import", "in", "instanceof", "let", "new", "of", "return", "set",
    "static", "super", "switch", "throw", "try", "typeof", "var", "void", "while", "with", "yield" }
local CONSTANTS = set { "true", "false", "null", "undefined", "NaN", "Infinity", "this" }
local BUILTINS = set { "console", "window", "document", "globalThis", "Math", "JSON", "Object", "Array",
    "String", "Number", "Boolean", "Symbol", "Promise", "Map", "Set", "WeakMap", "WeakSet", "Date",
    "RegExp", "Error", "parseInt", "parseFloat", "isNaN", "require", "module", "exports", "process" }

local M = { name = "javascript", comment = "//" }

function M.indentAfter(line)
    return line:find("[%({%[]$") ~= nil or line:find("=>$") ~= nil
end

-- After these token kinds a "/" is a division; after any other, it opens a regex.
local VALUE_KIND = { number = true, string = true, constant = true, builtin = true, ["function"] = true,
    type = true, ident = true }

-- End (inclusive) of the `quote` string started at `i`, or nil if the line ends before the closing quote.
local function stringEnd(line, i, quote)
    local j, len = i + 1, #line
    while j <= len do
        local d = line:sub(j, j)
        if d == "\\" then j = j + 2
        elseif d == quote then return j
        else j = j + 1 end
    end
    return nil
end

-- End of the regex literal started at `i`, including flags, or nil.
local function regexEnd(line, i)
    local j, len, inClass = i + 1, #line, false
    while j <= len do
        local d = line:sub(j, j)
        if d == "\\" then j = j + 1
        elseif d == "[" then inClass = true
        elseif d == "]" then inClass = false
        elseif d == "/" and not inClass then
            local _, e = line:find("^[%a]*", j + 1)
            return e
        end
        j = j + 1
    end
    return nil
end

---@param line string
---@param state string|nil
function M.tokenize(line, state)
    local toks = {}
    local i, len = 1, #line
    local last -- kind of the last significant token (decides "/" = division or regex)

    if state == "c" then
        local _, e = line:find("*/", 1, true)
        if not e then
            if len > 0 then push(toks, 1, len, "comment") end
            return toks, "c"
        end
        push(toks, 1, e, "comment")
        i, state = e + 1, nil
    elseif state == "t" then
        local j, e = 1, nil
        while j <= len do
            local d = line:sub(j, j)
            if d == "\\" then j = j + 2
            elseif d == "`" then e = j break
            else j = j + 1 end
        end
        if not e then
            if len > 0 then push(toks, 1, len, "string") end
            return toks, "t"
        end
        push(toks, 1, e, "string")
        i, state, last = e + 1, nil, "string"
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
        elseif c == '"' or c == "'" then
            local e = stringEnd(line, i, c) or len
            push(toks, i, e, "string")
            i, last = e + 1, "string"
        elseif c == "`" then
            local e = stringEnd(line, i, "`")
            if not e then
                push(toks, i, len, "string")
                return toks, "t"
            end
            push(toks, i, e, "string")
            i, last = e + 1, "string"
        elseif c == "/" and not VALUE_KIND[last] and last ~= "close" and regexEnd(line, i) then
            local e = regexEnd(line, i)
            push(toks, i, e, "string")
            i, last = e + 1, "string"
        elseif c:find("%d") or (c == "." and line:find("^%.%d", i)) then
            local _, e = line:find("^0[xX][%x_]+n?", i)
            if not e then _, e = line:find("^0[bB][01_]+n?", i) end
            if not e then _, e = line:find("^0[oO][0-7_]+n?", i) end
            if not e then _, e = line:find("^[%d_]*%.?[%d_]+[eE][+-]?%d+", i) end
            if not e then _, e = line:find("^[%d_]+%.?[%d_]*n?", i) end
            if not e then _, e = line:find("^%.[%d_]+", i) end
            push(toks, i, e, "number")
            i, last = e + 1, "number"
        elseif c:find("[%a_$]") then
            local _, e = line:find("^[%w_$]+", i)
            local word = line:sub(i, e)
            local kind
            if KEYWORDS[word] then kind = "keyword"
            elseif CONSTANTS[word] then kind = "constant"
            elseif BUILTINS[word] then kind = "builtin"
            elseif line:find("^%s*%(", e + 1) then kind = "function"
            elseif word:find("^%u") and word:find("%l") then kind = "type" end
            if kind then push(toks, i, e, kind) end
            -- keywords such as `return` and `typeof` are followed by an expression (regex possible)
            last = (kind == "keyword") and "keyword" or (kind or "ident")
            i = e + 1
        elseif c:find("[%+%-%*/%%=<>!&|%^~%?:%.,;]") then
            local _, e = line:find("^[%+%-%*/%%=<>!&|%^~%?:%.,;]+", i)
            push(toks, i, e, "operator")
            i, last = e + 1, "operator"
        else
            last = (c == ")" or c == "]" or c == "}") and "close" or "open"
            i = i + 1
        end
    end
    return toks, nil
end

return M
