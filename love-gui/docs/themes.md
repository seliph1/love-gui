# Temas e estilos

Código: `render/theme.lua` (formato, registro, herança), `render/style.lua` (resolução para um elemento), `themes/{classic,dark,light}.lua`. 9-patch: `render/ninepatch.lua`.

## Usar

```lua
local gui = GUI.new({ theme = "dark" })   -- nome, definição (tabela) ou Theme; padrão: "dark"
gui:setTheme("light")                      -- troca em tempo de execução
GUI.registerTheme("meu", { extends = "dark", colors = { accent = { 1, 0.5, 0 } } })
```

`setTheme` relayouta a árvore inteira e chama `el:onThemeChanged(theme)` em cada elemento que o define (use-o para descartar caches que dependam do tema).

Um widget pega valores assim, sem conhecer o tema:

```lua
local Button = GUI.Element:extend()
Button.styleName = "button"                -- qual entrada de `styles` usar (padrão: "default")

function Button:drawSelf(r, x, y)
    local radius = self:getStyle("radius", 0)           -- getStyle(prop, fallback)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), radius)
    r:printIn(self.label, x, y, self.w, self.h, "center", self:getStyle("fg"), GUI.Style.font(self, r))
end
```

Os estados vêm dos flags do elemento (`pressed`, `checked` — definidos pelo widget), do foco e do hover do contexto e de `enabled` (herdado dos ancestrais).

## Formato do tema

```lua
return {
    name = "dark",
    extends = "classic",                    -- opcional; nome registrado ou Theme
    colors  = { surface = { 0.18, 0.19, 0.22 }, text = { 0.9, 0.9, 0.9 }, ... },
    metrics = { fontSize = 14, padding = 6, radius = 3, ... },
    styles  = {
        default = { bg = "@surface", fg = "@text", disabled = { fg = "@textDisabled" } },
        button  = { bg = "@button", hover = { bg = "@buttonHover" }, pressed = { bg = "@buttonPressed" } },
    },
}
```

- **Tokens:** um valor `"@nome"` vira `colors.nome` (ou, se não houver, `metrics.nome`). Um token inexistente lança erro. Por isso `dark`/`light` só redefinem `colors`/`metrics` e herdam todos os `styles` do `classic`.
- **Propriedades** são livres (`bg`, `fg`, `borderColor`, `borderWidth`, `radius`, `padding`, `fontSize`, `fontPath`, ...). `false` é um valor válido (ex.: `label.bg = false`); `nil` significa "não definido, procure no próximo nível".
- **Estados** reservados, do mais ao menos prioritário: `disabled`, `pressed`, `checked`, `focused`, `hover`. São sub-tabelas do estilo.
- **Herança de tema:** `extends` funde em profundidade (tabelas) por cima do tema-pai; cores são valores e substituídas inteiras. O pai nunca é alterado; ciclos lançam erro.
- **Herança de estilo:** `extends = "outro"` dentro de um estilo; sem ele, herda de `default`.

## Precedência (maior → menor)

Para a propriedade `p` de um elemento, com estados ativos `E`:

1. `el.style[estado][p]` para cada estado de `E` (variante explícita da instância)
2. `el.style[p]` (valor explícito da instância)
3. Tema, estilo `el.styleName`: para cada estilo da cadeia (próprio → seus `extends` → `default`): variantes de estado de `E`, depois o valor base. **O estilo mais específico vence o mais geral, mesmo contra uma variante de estado do geral.**
4. `fallback` passado a `getStyle`

Consequência de (2) antes de (3): um `el.style.bg` explícito vale em todos os estados, inclusive hover. Para mudar só um estado, use `el.style = { hover = { bg = ... } }`.

Ainda não existe herança pela árvore de elementos (um filho não herda `fg` do pai): cada elemento resolve pelo próprio `styleName`.

## Estilos do tema padrão

`default`, `panel`, `label`, `button`, `input`, `window`, `titlebar`. Cada widget das fases seguintes adiciona a sua entrada em `classic.lua` (usando tokens) e herda nos demais temas.

## 9-patch (`render/ninepatch.lua`)

```lua
local np = GUI.NinePatch.new(image, { 4, 4, 4, 4 })      -- esq, topo, dir, base (px da imagem); ou um número
local np = GUI.NinePatch.new(atlas, 3, { region = { 32, 0, 32, 32 } })
r:ninePatch(np, x, y, w, h, color)                         -- ou np:draw(x, y, w, h)
```

Cantos com tamanho fixo; bordas e centro esticados. Margem 0 omite as células correspondentes (barras e divisores de 3 partes). Destino menor que as margens encolhe-as proporcionalmente. Para pixel art, `image:setFilter("nearest")` e posições inteiras. Não há modo "ladrilhar" (ainda).

## Próximo passo (não implementado): pacotes de tema com sprites

Observações sobre os assets em `themes/win98/` (texturas soltas de Godot, sem as margens do `.tres`) e `themes/flat/` (sprites `UI_Flat_*` numerados por variante/estado): as convenções de nome e de estado diferem, e as margens de 9-patch não estão nos arquivos. Proposta, a validar antes de implementar:

- Cada pacote tem um **manifesto** (`themes/<pacote>/theme.lua`) que é um tema comum (mesmos `colors/metrics/styles`) mais uma tabela `skins` mapeando cada pedaço de arte para o vocabulário comum: `skins.button = { normal = {image=..., margins=...}, hover = ..., pressed = ... }`, com `region` quando vier de atlas.
- Estilos referenciam a skin por uma propriedade (`skin = "@button"`); o widget desenha `skin` se existir, senão cai em `bg/borderColor`. Assim o código dos widgets não muda e um tema sem arte continua funcionando.
- O manifesto é a única parte específica de cada pacote; o resolvedor de estados e a precedência desta página valem sem mudanças (a skin do estado vem da mesma busca por variante de estado).
- Carregamento de imagens fica no pacote (caminhos relativos à pasta), com cache e liberação no `Context:destroy`/troca de tema (`onThemeChanged`).
