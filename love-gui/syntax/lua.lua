-- Lua 5.1/LuaJIT/LÖVE lexer. State between lines: "c:N" (long comment of level N)
-- or "s:N" (long string of level N).
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push, set = Syntax.push, Syntax.set

local KEYWORDS = set { "and", "break", "do", "else", "elseif", "end", "for", "function", "goto", "if",
    "in", "local", "not", "or", "repeat", "return", "then", "until", "while" }
local CONSTANTS = set { "true", "false", "nil" }
local BUILTINS = set { "self", "_G", "_ENV", "_VERSION", "require", "print", "pairs", "ipairs", "type",
    "tostring", "tonumber", "setmetatable", "getmetatable", "error", "assert", "pcall", "xpcall",
    "select", "next", "rawget", "rawset", "rawequal", "unpack", "loadstring", "load", "dofile",
    "collectgarbage", "string", "table", "math", "os", "io", "coroutine", "debug", "package",
    "bit", "jit", "ffi", "love", "utf8" }

local M = { name = "lua", comment = "--" }

-- Does the line (without leading/trailing spaces) open a block? Used to indent the next line on Enter.
function M.indentAfter(line)
    return line:find("[%({%[]$") ~= nil
        or line:find("%f[%w_]then$") ~= nil or line:find("%f[%w_]do$") ~= nil
        or line:find("%f[%w_]else$") ~= nil or line:find("%f[%w_]repeat$") ~= nil
        or line:find("%f[%w_]function%s*[%w_%.:]*%s*%b()$") ~= nil
end

-- Last byte of the closing "]==]" of level `level` starting from `from`, or nil.
local function closeLong(line, from, level)
    local _, e = line:find("]" .. ("="):rep(level) .. "]", from, true)
    return e
end

---@param line string
---@param state string|nil
function M.tokenize(line, state)
    local toks = {}
    local i, len = 1, #line
    local prev -- last word (for "function name")

    if state then
        local kind, level = state:match("^(%a):(%d+)$")
        local e = closeLong(line, 1, tonumber(level))
        local name = kind == "c" and "comment" or "string"
        if not e then
            if len > 0 then push(toks, 1, len, name) end
            return toks, state
        end
        push(toks, 1, e, name)
        i, state = e + 1, nil
    end

    while i <= len do
        local c = line:sub(i, i)
        if c:find("%s") then
            i = select(2, line:find("^%s+", i)) + 1
        elseif c == "-" and line:sub(i + 1, i + 1) == "-" then
            local eq = line:match("^%-%-%[(=*)%[", i)
            if eq then
                local e = closeLong(line, i + #eq + 4, #eq)
                if not e then
                    push(toks, i, len, "comment")
                    return toks, "c:" .. #eq
                end
                push(toks, i, e, "comment")
                i = e + 1
            else
                push(toks, i, len, "comment")
                i = len + 1
            end
        elseif c == "[" and line:find("^%[=*%[", i) then
            local eq = line:match("^%[(=*)%[", i)
            local e = closeLong(line, i + #eq + 2, #eq)
            if not e then
                push(toks, i, len, "string")
                return toks, "s:" .. #eq
            end
            push(toks, i, e, "string")
            i = e + 1
        elseif c == '"' or c == "'" then
            local j = i + 1
            while j <= len do
                local d = line:sub(j, j)
                if d == "\\" then j = j + 2
                elseif d == c then break
                else j = j + 1 end
            end
            local e = math.min(j, len)
            push(toks, i, e, "string")
            i = e + 1
        elseif c:find("%d") or (c == "." and line:find("^%.%d", i)) then
            local _, e = line:find("^0[xX][%x%.]+", i)
            if not e then _, e = line:find("^%d*%.?%d+[eE][+-]?%d+", i) end
            if not e then _, e = line:find("^%d+%.?%d*", i) end
            if not e then _, e = line:find("^%.%d+", i) end
            push(toks, i, e, "number")
            i = e + 1
        elseif c:find("[%a_]") then
            local _, e = line:find("^[%w_]+", i)
            local word = line:sub(i, e)
            local kind
            if KEYWORDS[word] then kind = "keyword"
            elseif CONSTANTS[word] then kind = "constant"
            elseif BUILTINS[word] then kind = "builtin"
            elseif prev == "function" or line:find("^%s*[%(\"'{]", e + 1) then kind = "function" end
            if kind then push(toks, i, e, kind) end
            prev = word
            i = e + 1
        elseif c:find("[%+%-%*/%%%^#=<>~&|:%.,;]") then
            local _, e = line:find("^[%+%-%*/%%%^#=<>~&|:%.,;]+", i)
            push(toks, i, e, "operator")
            prev = nil
            i = e + 1
        else
            i = i + 1 -- parentheses, braces and UTF-8 bytes: default color
            prev = nil
        end
    end
    return toks, nil
end

return M
