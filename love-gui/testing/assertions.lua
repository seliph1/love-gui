---@diagnostic disable
local A = {}

local function fmt(v) return type(v) == "string" and ("%q"):format(v) or tostring(v) end

function A.eq(actual, expected, msg)
    if actual ~= expected then
        error(("%sesperado %s, obtido %s"):format(msg and (msg .. ": ") or "", fmt(expected), fmt(actual)), 2)
    end
end

function A.truthy(v, msg) if not v then error(msg or "esperado valor verdadeiro", 2) end end
function A.falsy(v, msg) if v then error(msg or "esperado valor falso", 2) end end

-- Expects fn() to raise an error (optionally containing `pattern`, literal search).
function A.errors(fn, pattern, msg)
    local ok, err = pcall(fn)
    if ok then error(msg or "esperado erro, mas nada foi lançado", 2) end
    if pattern and not tostring(err):find(pattern, 1, true) then
        error(("erro não contém %s: %s"):format(fmt(pattern), tostring(err)), 2)
    end
end

return A
