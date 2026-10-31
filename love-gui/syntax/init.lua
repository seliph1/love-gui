-- Syntax highlighting: language registry and the lexer contract.
--
-- A lexer is a table with `tokenize(line, state) -> tokens, stateOut`:
--   * `line`  : one logical line (without "\n");
--   * `state` : state on entering the line (nil, string or number; only values comparable with ==),
--               which allows constructs that span lines (block comment, template);
--   * `tokens`: flat array {start, end, kind, start, end, kind, ...} in bytes (1-based,
--               end inclusive), in order. Whatever is not covered by a token uses the default color.
-- Optional fields: `comment` (line-comment prefix, e.g. "--"), `indentAfter`
-- (`fun(line): boolean`; receives the line without leading/trailing spaces and says whether the next one gains a level).
--
-- Token kinds (`Syntax.KINDS`): keyword, string, comment, number, constant, builtin,
-- function, type, operator, property, tag, attr, punct, escape, meta.
--
-- Use:  local lexer = Syntax.get("lua")   -- accepts aliases ("js", "json", "html", ...)
--       Syntax.register("toml", myLexer, { "tml" })
local prefix = (...)

---@class GUI.Lexer
---@field name string
---@field tokenize fun(line: string, state: any): integer[]|table, any
---@field comment? string
---@field indentAfter? fun(line: string): boolean

---@class GUI.Syntax
local Syntax = {}

Syntax.KINDS = {
    "keyword", "string", "comment", "number", "constant", "builtin", "function", "type",
    "operator", "property", "tag", "attr", "punct", "escape", "meta",
}

local lexers = {}  -- canonical name -> lexer
local aliases = {} -- alias -> canonical name
local builtin = {  -- modules loaded only when the language is requested
    lua = { "lua" },
    javascript = { "javascript", "js", "mjs", "jsx" },
    json = { "json", "jsonc" },
    xml = { "xml", "html", "xhtml", "svg", "xaml" },
    bbcode = { "bbcode", "bb" },
    markdown = { "markdown", "md", "mdown" },
    glsl = { "glsl", "frag", "vert", "shader" },
}
for name, names in pairs(builtin) do
    for _, alias in ipairs(names) do aliases[alias] = name end
end

---Registers a language (replaces one with the same name).
---@param name string
---@param lexer GUI.Lexer
---@param extra? string[]  # aliases adicionais
function Syntax.register(name, lexer, extra)
    name = name:lower()
    lexer.name = lexer.name or name
    lexers[name] = lexer
    aliases[name] = name
    for _, alias in ipairs(extra or {}) do aliases[alias:lower()] = name end
end

---Lexer of a language by name or alias (case-insensitive). nil = plain text.
---@param name string|nil
---@return GUI.Lexer|nil
function Syntax.get(name)
    if not name or name == "" or name == "text" or name == "plain" then return nil end
    name = name:lower():gsub("^%.", "")
    local canonical = aliases[name]
    if not canonical then return nil end
    local lexer = lexers[canonical]
    if not lexer then
        lexer = require(prefix:gsub("%.init$", "") .. "." .. canonical)
        lexer.name = lexer.name or canonical
        lexers[canonical] = lexer
    end
    return lexer
end

---Lexer by file extension ("main.lua" -> lua). nil if unknown.
---@param path string
---@return GUI.Lexer|nil
function Syntax.forFile(path)
    return Syntax.get(path:match("%.([%w_]+)$"))
end

---Tokenizes a whole text (useful in tests and tools): returns, per line, the tokens.
---@param lexer GUI.Lexer
---@param text string
---@return table[]
function Syntax.tokenize(lexer, text)
    local out, state = {}, nil
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        local toks
        toks, state = lexer.tokenize(line, state)
        out[#out + 1] = toks
    end
    return out
end

---@param toks integer[integer, integer, string]
---@param s integer
---@param e integer
---@param kind string
function Syntax.push(toks, s, e, kind)
    local n = #toks
    toks[n + 1], toks[n + 2], toks[n + 3] = s, e, kind
end

---Set from a list of words.
---@param words string[]
---@return table<string, true>
function Syntax.set(words)
    local t = {}
    for _, w in ipairs(words) do t[w] = true end
    return t
end

return Syntax
