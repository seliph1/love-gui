# Realce de sintaxe e `CodeEditor`

`GUI.CodeEditor` é um `TextInput` multilinha (cursor, seleção, histórico, clipboard e UTF-8 do
`InputField`) com fonte monoespaçada, calha de números de linha e realce por linguagem.

```lua
local ed = gui:add(GUI.CodeEditor.new({ x = 10, y = 10, w = 500, h = 300, language = "lua", text = src }))
ed:setLanguage("json")           -- troca o realce
ed:on("change", function(ev) ... end)
```

Props: as do `TextInput` mais `language`, `lexer`, `showLineNumbers`, `tabSize`, `autoIndent`,
`highlightCurrentLine`. Não há quebra automática de linha (uma linha lógica = uma linha visual).

Teclas: **Tab** insere espaços até a próxima coluna múltipla de `tabSize` (nunca `\t`); com várias
linhas selecionadas recua todas; **Shift+Tab** desrecua; **Enter** repete o recuo (e entra um nível
após `{`, `then`, `do`...); **Ctrl+/** comenta/descomenta. Em `readOnly` o Tab segue para a
navegação de foco.

## Estilo (`code`, herda de `textarea`)

Fonte: `assets/fonts/NotoSansMono-Regular.ttf` (`fontPath` no estilo `code` do tema `classic`).
Cores de token: `syntaxKeyword`, `syntaxString`, `syntaxComment`, `syntaxNumber`, `syntaxConstant`,
`syntaxBuiltin`, `syntaxFunction`, `syntaxType`, `syntaxOperator`, `syntaxProperty`, `syntaxTag`,
`syntaxAttr`, `syntaxPunct`, `syntaxEscape`, `syntaxMeta`. Sem elas vale uma paleta escura ou clara
embutida, escolhida pela luminância de `bg`. Também: `currentLine`, `gutterBg`, `gutterFg`,
`gutterActiveFg`, `gutterBorder`.

## Linguagens

| Nome | Aliases |
|---|---|
| `lua` | |
| `javascript` | `js`, `mjs`, `jsx` |
| `json` | `jsonc` (aceita comentários) |
| `xml` | `html`, `xhtml`, `svg`, `xaml` |
| `bbcode` | `bb` |
| `glsl` | `frag`, `vert`, `shader` (dialeto do LÖVE: `extern`, `Image`, `Texel`) |

`GUI.Syntax.get(nome)` devolve o lexer, `GUI.Syntax.forFile("a.lua")` escolhe pela extensão.

## Criar uma linguagem

Um lexer é uma tabela com `tokenize(line, state) -> tokens, stateOut`. `tokens` é um array plano
`{início, fim, tipo, ...}` em bytes (fim inclusivo); o que não tem token usa a cor padrão. `state`
(nil, string ou número) é o estado ao entrar na linha, o que permite comentários de bloco e
strings multilinha. Campos opcionais: `comment` (prefixo para Ctrl+/) e `indentAfter(linha)`.
Tipos: `keyword string comment number constant builtin function type operator property tag attr punct
escape meta`.

```lua
GUI.Syntax.register("ini", {
    comment = ";",
    tokenize = function(line, state)
        local toks = {}
        local s, e = line:find("^%s*%b[]")
        if s then GUI.Syntax.push(toks, s, e, "tag") end
        return toks, nil
    end,
}, { "cfg" })
ed:setLanguage("ini")
```

## Funcionamento e limitações

- Os tokens são calculados por linha, sob demanda (só até a última linha visível) e guardados em
  cache; editar uma linha só reprocessa a partir dela, e o trabalho para quando linha e estado
  de entrada voltam a coincidir com o cache.
- Linhas com mais de 1000 bytes (JS minificado) não são realçadas.
- Os lexers são aproximações, não parsers: não interpretam `${}` em templates JS, nem
  `<script>`/`<style>` dentro de HTML; regex literais em JS usam uma heurística (token anterior).
- Abrir um arquivo enorme e rolar direto ao fim lexa todas as linhas anteriores uma vez.
- Sem fechamento automático de colchetes, destaque de par de colchetes, busca ou dobra de código.
