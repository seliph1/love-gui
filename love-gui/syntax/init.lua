-- Realce de sintaxe: registro de linguagens e contrato dos lexers.
--
-- Um lexer é uma tabela com `tokenize(line, state) -> tokens, stateOut`:
--   * `line`  : uma linha lógica (sem "\n");
--   * `state` : estado ao entrar na linha (nil, string ou número; só valores comparáveis com ==),
--               o que permite construções que atravessam linhas (comentário de bloco, template);
--   * `tokens`: array plano {início, fim, tipo, início, fim, tipo, ...} em bytes (1-based,
--               fim inclusivo), em ordem. O que não está coberto por um token usa a cor padrão.
-- Campos opcionais: `comment` (prefixo de comentário de linha, p. ex. "--"), `indentAfter`
-- (`fun(line): boolean`; recebe a linha sem espaços nas pontas e diz se a próxima entra um nível).
--
-- Tipos de token (`Syntax.KINDS`): keyword, string, comment, number, constant, builtin,
-- function, type, operator, property, tag, attr, punct, escape, meta.
--
-- Uso:  local lexer = Syntax.get("lua")   -- aceita aliases ("js", "json", "html", ...)
--       Syntax.register("toml", meuLexer, { "tml" })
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

local lexers = {}  -- nome canônico -> lexer
local aliases = {} -- alias -> nome canônico
local builtin = {  -- módulos carregados só quando a linguagem é pedida
    lua = { "lua" },
    javascript = { "javascript", "js", "mjs", "jsx" },
    json = { "json", "jsonc" },
    xml = { "xml", "html", "xhtml", "svg", "xaml" },
    bbcode = { "bbcode", "bb" },
    glsl = { "glsl", "frag", "vert", "shader" },
}
for name, names in pairs(builtin) do
    for _, alias in ipairs(names) do aliases[alias] = name end
end

---Registra uma linguagem (substitui a de mesmo nome).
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

---Lexer de uma linguagem pelo nome ou alias (sem diferenciar maiúsculas). nil = texto simples.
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

---Lexer pela extensão do arquivo ("main.lua" -> lua). nil se desconhecida.
---@param path string
---@return GUI.Lexer|nil
function Syntax.forFile(path)
    return Syntax.get(path:match("%.([%w_]+)$"))
end

---Tokeniza um texto inteiro (útil em testes e ferramentas): devolve, por linha, os tokens.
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

---Conjunto a partir de uma lista de palavras.
---@param words string[]
---@return table<string, true>
function Syntax.set(words)
    local t = {}
    for _, w in ipairs(words) do t[w] = true end
    return t
end

return Syntax
