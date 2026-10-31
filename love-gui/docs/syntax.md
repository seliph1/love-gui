# Syntax highlighting and `CodeEditor`

`GUI.CodeEditor` is a multiline `TextInput` (cursor, selection, history, clipboard and UTF-8 from the
`InputField`) with a monospaced font, a line-number gutter and per-language highlighting.

```lua
local ed = gui:add(GUI.CodeEditor.new({ x = 10, y = 10, w = 500, h = 300, language = "lua", text = src }))
ed:setLanguage("json")           -- switches the highlighting
ed:on("change", function(ev) ... end)
```

Props: those of `TextInput` plus `language`, `lexer`, `showLineNumbers`, `tabSize`, `autoIndent`,
`highlightCurrentLine`. There is no automatic line wrapping (one logical line = one visual line).

Keys: **Tab** inserts spaces up to the next column that is a multiple of `tabSize` (never `\t`); with
several lines selected it indents them all; **Shift+Tab** unindents; **Enter** repeats the indent (and
goes one level in after `{`, `then`, `do`...); **Ctrl+/** comments/uncomments. In `readOnly` mode Tab
goes on to focus navigation.

## Style (`code`, inherits from `textarea`)

Font: `assets/fonts/NotoSansMono-Regular.ttf` (`fontPath` in the `classic` theme's `code` style).
Token colors: `syntaxKeyword`, `syntaxString`, `syntaxComment`, `syntaxNumber`, `syntaxConstant`,
`syntaxBuiltin`, `syntaxFunction`, `syntaxType`, `syntaxOperator`, `syntaxProperty`, `syntaxTag`,
`syntaxAttr`, `syntaxPunct`, `syntaxEscape`, `syntaxMeta`. Without them, a built-in dark or light
palette applies, chosen by the luminance of `bg`. Also: `currentLine`, `gutterBg`, `gutterFg`,
`gutterActiveFg`, `gutterBorder`.

## Languages

| Name | Aliases |
|---|---|
| `lua` | |
| `javascript` | `js`, `mjs`, `jsx` |
| `json` | `jsonc` (accepts comments) |
| `xml` | `html`, `xhtml`, `svg`, `xaml` |
| `bbcode` | `bb` |
| `markdown` | `md`, `mdown` (fenced code is highlighted with the lexer of its language) |
| `glsl` | `frag`, `vert`, `shader` (LÖVE's dialect: `extern`, `Image`, `Texel`) |

`GUI.Syntax.get(name)` returns the lexer, `GUI.Syntax.forFile("a.lua")` picks one by extension.

## Creating a language

A lexer is a table with `tokenize(line, state) -> tokens, stateOut`. `tokens` is a flat array
`{start, end, kind, ...}` in bytes (end inclusive); whatever has no token uses the default color.
`state` (nil, string or number) is the state on entering the line, which allows block comments and
multiline strings. Optional fields: `comment` (prefix for Ctrl+/) and `indentAfter(line)`.
Kinds: `keyword string comment number constant builtin function type operator property tag attr punct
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

## How it works and limitations

- Tokens are computed per line, on demand (only up to the last visible line) and cached; editing a line
  only reprocesses from it onward, and the work stops when the line and the input state match the cache
  again.
- Lines longer than 1000 bytes (minified JS) are not highlighted.
- The lexers are approximations, not parsers: they do not interpret `${}` in JS templates, nor
  `<script>`/`<style>` inside HTML; JS regex literals use a heuristic (the previous token).
- Opening a huge file and scrolling straight to the end lexes all the previous lines once.
- No automatic bracket closing, bracket-pair highlighting, search or code folding.
