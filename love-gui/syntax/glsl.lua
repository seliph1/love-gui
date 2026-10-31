-- Lexer de GLSL (o dialeto dos shaders do LÖVE, com `extern`, `Image` e `Texel`). Estado entre
-- linhas: "c" (comentário de bloco).
local Syntax = require((...):match("^(.*)%.[^.]+$"))
local push, set = Syntax.push, Syntax.set

local KEYWORDS = set { "if", "else", "for", "while", "do", "break", "continue", "return", "discard",
    "const", "uniform", "extern", "varying", "in", "out", "inout", "struct", "precision", "highp",
    "mediump", "lowp", "layout", "attribute" }
local TYPES = set { "void", "bool", "int", "uint", "float", "vec2", "vec3", "vec4", "ivec2", "ivec3",
    "ivec4", "bvec2", "bvec3", "bvec4", "mat2", "mat3", "mat4", "sampler2D", "Image", "ArrayImage",
    "CubeImage", "VolumeImage" }
local CONSTANTS = set { "true", "false" }
local BUILTINS = set { "sin", "cos", "tan", "asin", "acos", "atan", "pow", "exp", "log", "sqrt", "abs",
    "sign", "floor", "ceil", "fract", "mod", "min", "max", "clamp", "mix", "step", "smoothstep",
    "length", "distance", "dot", "cross", "normalize", "reflect", "refract", "Texel", "texture2D",
    "texture", "love_Position", "love_ScreenSize", "VertexColor", "VaryingTexCoord", "VaryingColor" }

local M = { name = "glsl", comment = "//" }

function M.indentAfter(line) return line:find("[%({%[]$") ~= nil end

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
        elseif c == "#" and line:sub(1, i - 1):find("^%s*$") then
            push(toks, i, len, "meta")
            i = len + 1
        elseif c:find("%d") or (c == "." and line:find("^%.%d", i)) then
            local _, e = line:find("^0[xX]%x+", i)
            if not e then _, e = line:find("^%d*%.?%d+[eE][+-]?%d+", i) end
            if not e then _, e = line:find("^%d+%.%d*", i) end
            if not e then _, e = line:find("^%.%d+", i) end
            if not e then _, e = line:find("^%d+", i) end
            if line:sub(e + 1, e + 1):find("[fFuU]") then e = e + 1 end
            push(toks, i, e, "number")
            i = e + 1
        elseif c:find("[%a_]") then
            local _, e = line:find("^[%w_]+", i)
            local word = line:sub(i, e)
            local kind
            if KEYWORDS[word] then kind = "keyword"
            elseif TYPES[word] then kind = "type"
            elseif CONSTANTS[word] then kind = "constant"
            elseif BUILTINS[word] then kind = "builtin"
            elseif line:find("^%s*%(", e + 1) then kind = "function" end
            if kind then push(toks, i, e, kind) end
            i = e + 1
        elseif c:find("[%+%-%*/%%=<>!&|%^~%?:%.,;]") then
            local _, e = line:find("^[%+%-%*/%%=<>!&|%^~%?:%.,;]+", i)
            push(toks, i, e, "operator")
            i = e + 1
        else
            i = i + 1
        end
    end
    return toks, nil
end

return M
