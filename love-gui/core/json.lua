-- Pure-Lua JSON / JSONC encoder and decoder (supports `//` and `/* */` comments and trailing commas).
local utf8 = require("utf8")

---@class GUI.JSON
local JSON = {}

---------------------------------------------------------------------------
-- Decoder
---------------------------------------------------------------------------

local ESCAPES = {
    ['"'] = '"', ['\\'] = '\\', ['/'] = '/',
    ['b'] = '\b', ['f'] = '\f', ['n'] = '\n', ['r'] = '\r', ['t'] = '\t',
}

local function lineCol(str, pos)
    local line, lastNl = 1, 0
    for i = 1, math.min(pos - 1, #str) do
        if str:byte(i) == 10 then
            line = line + 1
            lastNl = i
        end
    end
    return line, pos - lastNl
end

local function decodeError(str, pos, msg)
    local l, c = lineCol(str, pos)
    error(string.format("JSON decode error at line %d, column %d: %s", l, c, msg), 0)
end

local function skipWsAndComments(str, pos, len)
    while pos <= len do
        local b = str:byte(pos)
        if b == 32 or b == 9 or b == 10 or b == 13 then
            pos = pos + 1
        elseif b == 47 then -- '/'
            local b2 = str:byte(pos + 1)
            if b2 == 47 then -- '//'
                pos = pos + 2
                while pos <= len and str:byte(pos) ~= 10 do pos = pos + 1 end
            elseif b2 == 42 then -- '/*'
                local close = str:find("*/", pos + 2, true)
                if not close then decodeError(str, pos, "unterminated block comment") end
                pos = close + 2
            else
                break
            end
        else
            break
        end
    end
    return pos
end

local parseValue

local function parseString(str, pos, len)
    pos = pos + 1 -- skip opening '"'
    local start = pos
    local parts = nil
    while pos <= len do
        local b = str:byte(pos)
        if b == 34 then -- '"'
            local res
            if parts then
                if pos > start then parts[#parts + 1] = str:sub(start, pos - 1) end
                res = table.concat(parts)
            else
                res = str:sub(start, pos - 1)
            end
            return res, pos + 1
        elseif b == 92 then -- '\'
            if not parts then parts = {} end
            if pos > start then parts[#parts + 1] = str:sub(start, pos - 1) end
            pos = pos + 1
            if pos > len then decodeError(str, pos, "unterminated string escape") end
            local esc = str:sub(pos, pos)
            if ESCAPES[esc] then
                parts[#parts + 1] = ESCAPES[esc]
                pos = pos + 1
            elseif esc == "u" then
                local hex = str:sub(pos + 1, pos + 4)
                if not hex:match("^%x%x%x%x$") then
                    decodeError(str, pos, "invalid unicode escape \\u" .. hex)
                end
                local code = tonumber(hex, 16)
                pos = pos + 5
                -- Handle UTF-16 surrogate pairs
                if code >= 0xD800 and code <= 0xDBFF and str:sub(pos, pos + 1) == "\\u" then
                    local hex2 = str:sub(pos + 2, pos + 5)
                    if hex2:match("^%x%x%x%x$") then
                        local low = tonumber(hex2, 16)
                        if low >= 0xDC00 and low <= 0xDFFF then
                            code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
                            pos = pos + 6
                        end
                    end
                end
                parts[#parts + 1] = utf8.char(code)
            else
                decodeError(str, pos, "invalid escape character '\\" .. esc .. "'")
            end
            start = pos
        elseif b < 32 then
            decodeError(str, pos, "unescaped control character in string")
        else
            pos = pos + 1
        end
    end
    decodeError(str, pos, "unterminated string")
end

local function parseNumber(str, pos)
    local _, e = str:find("^%-?%d+%.?%d*[eE]?[+-]?%d*", pos)
    if not e then decodeError(str, pos, "invalid number") end
    local sub = str:sub(pos, e)
    local num = tonumber(sub)
    if not num then decodeError(str, pos, "invalid number '" .. sub .. "'") end
    return num, e + 1
end

local function parseArray(str, pos, len)
    pos = pos + 1 -- skip '['
    local arr, idx = {}, 1
    pos = skipWsAndComments(str, pos, len)
    if pos <= len and str:byte(pos) == 93 then -- ']'
        return arr, pos + 1
    end
    while pos <= len do
        local val
        val, pos = parseValue(str, pos, len)
        arr[idx] = val
        idx = idx + 1
        pos = skipWsAndComments(str, pos, len)
        local b = str:byte(pos)
        if b == 44 then -- ','
            pos = skipWsAndComments(str, pos + 1, len)
            if pos <= len and str:byte(pos) == 93 then -- trailing comma before ']'
                return arr, pos + 1
            end
        elseif b == 93 then -- ']'
            return arr, pos + 1
        else
            decodeError(str, pos, "expected ',' or ']' in array")
        end
    end
    decodeError(str, pos, "unterminated array")
end

local function parseObject(str, pos, len)
    pos = pos + 1 -- skip '{'
    local obj = {}
    pos = skipWsAndComments(str, pos, len)
    if pos <= len and str:byte(pos) == 125 then -- '}'
        return obj, pos + 1
    end
    while pos <= len do
        if str:byte(pos) ~= 34 then
            decodeError(str, pos, "expected string key in object")
        end
        local key
        key, pos = parseString(str, pos, len)
        pos = skipWsAndComments(str, pos, len)
        if str:byte(pos) ~= 58 then -- ':'
            decodeError(str, pos, "expected ':' after object key")
        end
        pos = skipWsAndComments(str, pos + 1, len)
        local val
        val, pos = parseValue(str, pos, len)
        obj[key] = val
        pos = skipWsAndComments(str, pos, len)
        local b = str:byte(pos)
        if b == 44 then -- ','
            pos = skipWsAndComments(str, pos + 1, len)
            if pos <= len and str:byte(pos) == 125 then -- trailing comma before '}'
                return obj, pos + 1
            end
        elseif b == 125 then -- '}'
            return obj, pos + 1
        else
            decodeError(str, pos, "expected ',' or '}' in object")
        end
    end
    decodeError(str, pos, "unterminated object")
end

parseValue = function(str, pos, len)
    pos = skipWsAndComments(str, pos, len)
    if pos > len then decodeError(str, pos, "unexpected end of input") end
    local b = str:byte(pos)
    if b == 123 then -- '{'
        return parseObject(str, pos, len)
    elseif b == 91 then -- '['
        return parseArray(str, pos, len)
    elseif b == 34 then -- '"'
        return parseString(str, pos, len)
    elseif b == 45 or (b >= 48 and b <= 57) then -- '-' or '0'..'9'
        return parseNumber(str, pos)
    elseif str:sub(pos, pos + 3) == "true" then
        return true, pos + 4
    elseif str:sub(pos, pos + 4) == "false" then
        return false, pos + 5
    elseif str:sub(pos, pos + 3) == "null" then
        return nil, pos + 4
    else
        decodeError(str, pos, "unexpected token '" .. str:sub(pos, pos) .. "'")
    end
end

---Decodes a JSON / JSONC string into a Lua value.
---@param str string
---@return any
function JSON.decode(str)
    assert(type(str) == "string", "JSON.decode: expected a string")
    local len = #str
    -- Strip optional UTF-8 BOM
    local start = (str:sub(1, 3) == "\239\187\191") and 4 or 1
    local val, pos = parseValue(str, start, len)
    pos = skipWsAndComments(str, pos, len)
    if pos <= len then
        decodeError(str, pos, "unexpected trailing content")
    end
    return val
end

---------------------------------------------------------------------------
-- Encoder
---------------------------------------------------------------------------

local ENCODE_ESCAPES = {
    ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b',
    ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t',
}

local function escapeChar(c)
    return ENCODE_ESCAPES[c] or string.format("\\u%04x", c:byte())
end

local function encodeString(s)
    return '"' .. s:gsub('[%z\1-\31\\"]', escapeChar) .. '"'
end

local function isArray(t)
    local count = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
            return false, 0
        end
        count = count + 1
    end
    for i = 1, count do
        if rawget(t, i) == nil then return false, 0 end
    end
    return true, count
end

local function encodeValue(val, indentStr, depth, seen)
    local t = type(val)
    if val == nil then
        return "null"
    elseif t == "boolean" then
        return val and "true" or "false"
    elseif t == "number" then
        if val ~= val or val <= -math.huge or val >= math.huge then
            error("JSON.encode: cannot encode NaN or Infinity", 0)
        end
        return string.format("%.14g", val)
    elseif t == "string" then
        return encodeString(val)
    elseif t == "table" then
        if seen[val] then error("JSON.encode: circular reference in table", 0) end
        seen[val] = true
        local arr, n = isArray(val)
        local pad = indentStr and string.rep(indentStr, depth + 1) or nil
        local closePad = indentStr and string.rep(indentStr, depth) or nil
        local res
        if arr then
            if n == 0 then
                res = "[]"
            else
                local items = {}
                for i = 1, n do
                    items[i] = (pad or "") .. encodeValue(val[i], indentStr, depth + 1, seen)
                end
                res = indentStr
                    and ("[\n" .. table.concat(items, ",\n") .. "\n" .. closePad .. "]")
                    or ("[" .. table.concat(items, ",") .. "]")
            end
        else
            local keys = {}
            for k, v in pairs(val) do
                if type(v) ~= "function" and type(v) ~= "userdata" and type(v) ~= "thread" then
                    keys[#keys + 1] = k
                end
            end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            if #keys == 0 then
                res = "{}"
            else
                local sep = indentStr and ": " or ":"
                local items = {}
                for i, k in ipairs(keys) do
                    local ks = encodeString(tostring(k))
                    local vs = encodeValue(val[k], indentStr, depth + 1, seen)
                    items[i] = (pad or "") .. ks .. sep .. vs
                end
                res = indentStr
                    and ("{\n" .. table.concat(items, ",\n") .. "\n" .. closePad .. "}")
                    or ("{" .. table.concat(items, ",") .. "}")
            end
        end
        seen[val] = nil
        return res
    else
        error("JSON.encode: unsupported type '" .. t .. "'", 0)
    end
end

---Encodes a Lua value as a JSON string.
---@param val any
---@param opts? boolean|{ indent?: integer|string }
---@return string
function JSON.encode(val, opts)
    local indentStr = nil
    if opts == true then
        indentStr = "  "
    elseif type(opts) == "table" and opts.indent then
        local indent = opts.indent
        if type(indent) == "number" then
            indentStr = string.rep(" ", indent)
        else
            indentStr = tostring(indent)
        end
    end
    return encodeValue(val, indentStr, 0, {})
end

return JSON

