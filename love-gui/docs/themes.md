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

A mesma regra vale para o **tipo de desenho** do fundo: um `bg` explícito na instância (`el.style.bg`, inclusive `false`, ou o `bg` da variante de um estado ativo) vence a skin e o painter (`paint`) do tema, e o elemento é desenhado com a cor e a borda do estilo (`Style.hasOwnBackground`). Se a instância também define `skin` ou `paint`, esses voltam a valer. Sem isso, um `Container` colorido de propósito apareceria com o painel do tema em temas com sprites.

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

## Painters: temas que se desenham sozinhos (`win98css`)

Além de cores, métricas e skins de imagem, um estilo pode trazer **painters**: funções que desenham uma parte do widget no lugar do desenho padrão. O widget só pergunta ao tema (`Style.paint`); toda a lógica de como o tema é desenhado fica na pasta dele. É assim que `win98css` é feito, sem texturas: chanfros de 1–2 px em quatro cores do sistema, como as recriações em CSS (98.css).

```lua
-- themes/meu_tema.lua
styles = {
    button = { paint = function(el, r, x, y, w, h, st, info)
        r:rect(x, y, w, h, el:getStyle("bg"))
        -- ...desenha a moldura; st.pressed / st.hover / st.focused / st.disabled / st.checked
    end, borderWidth = 2 },
}
```

Assinatura: `fn(el, r, x, y, w, h, st, info)`. `st` é uma tabela reaproveitada com os flags do elemento (só vale durante a chamada); `info` é opcional, passada pelo widget (aba ativa, nó expandido...). Cores e medidas continuam vindo de `el:getStyle(...)`, então um tema derivado muda a aparência trocando cores. Painters herdam e aceitam variantes de estado como qualquer propriedade. Sem painter, vale a skin e depois o desenho padrão. `borderWidth` informa a largura da moldura que o painter desenha (é o que `Style.inset` e os campos de texto usam para recuar o conteúdo).

| Propriedade | Parte desenhada | Quem chama |
|---|---|---|
| `paint` | fundo do elemento (substitui skin, `bg` e borda) | `Style.drawBackground` (todos os widgets de fundo) e Separator |
| `borderPaint` | só a moldura, redesenhada por cima dos filhos | `Style.drawBorder` (ListView) |
| `indicatorPaint` | indicador inteiro (caixa, rádio, trilho + botão) | Checkbox, Radio, Toggle |
| `arrowPaint` | botão da seta; seta do nó (`info.expanded`) | Dropdown, ComboBox, Tree |
| `trackPaint`, `thumbPaint`, `fillPaint` | trilho, polegar e preenchimento | Slider, ProgressBar (`fillPaint`) |
| `trackPaint`, `decPaint`, `incPaint`, `thumbPaint` | trilho, botões de seta e polegar | Scrollbar |
| `spinPaint` | os dois botões empilhados | SpinBox |
| `bodyPaint`, `tabPaint` | corpo e cada aba (`info`: `active`, `hover`, `index`, `minX`, `maxX`) | Tabs |
| `headerPaint` | cada título (`info`: `index`, `sorted`) | Table |
| `glyphPaint` | ícone do botão da barra de título (`el.kind`) | botões da janela |
| `focusPaint` | indicador de foco (`fn(el, r, x, y, w, h)`) | qualquer elemento focado |

Props genéricas (valem em qualquer tema): `pressedOffset` (o texto do botão desce N px ao pressionar) e `disabledShadow` (cor da sombra do texto desativado, relevo do Windows).

**Pasta do `win98css`** (`themes/win98css/`): `theme.lua` (cores `bevelHi/Light/Shadow/Dark`, gradientes da barra de título ativa e inativa, estilos ligados aos painters), `draw.lua` (chanfros, xadrez do trilho, indicadores, setas) e `pixmaps.lua` (pixel art: marca, rádio, ícones da janela, setas). A janela inativa usa o degradê cinza (estado base do estilo `titlebar`) e a ativa o azul (`checked`). Só as primitivas neutras ficam no `Renderer`: `r:bitmap(x, y, rows, palette)`, `r:gradient(x, y, w, h, c1, c2)` (malha em cache) e `r:dotRect(...)`.

Limitações: a fonte é a Roboto (`assets/fonts/Roboto-Regular.ttf`, 12 px; só há o peso regular, então o negrito do título é simulado desenhando o texto 2 vezes; substituiu a MS Sans Serif, que é proprietária); sem hover nos botões (como o Windows 98); menus e barra de menus são planos; a seta do spin e do dropdown é um só desenho.

## Pacotes de tema com sprites (skins)

Um pacote é uma pasta em `themes/<nome>/` com um manifesto `theme.lua` (um tema comum, normalmente `extends = "classic"`) e os assets. Os temas embutidos são descobertos na pasta `themes/` (arquivo `themes/<nome>.lua` ou pacote `themes/<nome>/theme.lua`): basta criar a pasta, sem registrar em lista. `GUI.Theme.list()` devolve os nomes disponíveis (embutidos e registrados) em ordem alfabética, útil para um seletor de tema. Embutidos com sprites: `cs2d` (janelas cinza translúcidas e arredondadas; BMPs do CS2D) e `sproutlands` (pack Sprout Lands: painéis e botões em tons de areia, campos claros). A arte desses dois **não é redistribuída** (licenças que não permitem): o repositório versiona só o `theme.lua` do `sproutlands`; a pasta `themes/cs2d/` inteira (inclusive o `theme.lua`) é ignorada pelo git, só existe localmente e foi removida do histórico (`.gitignore`, `CREDITS.md`). O manifesto declara `requires = { "caminho/do/arquivo", ... }`; se algum arquivo faltar, o tema some de `Theme.list()` e `Theme.find` lança um erro dizendo quais faltam (`Theme.missingFiles(def)`). Use como qualquer tema: `GUI.new({ theme = "sproutlands" })`.

O manifesto é a única parte específica de cada pacote. Ele traduz a organização própria da arte para o vocabulário comum, com uma tabela `skins`:

```lua
local root = (...):gsub("%.theme$", ""):gsub("%.", "/")   -- "love-gui/themes/sproutlands"
return {
    extends = "classic",
    skins = {
        button = {                                            -- skins[nome][estado]
            normal  = { image = root .. "/textures/button_normal.png", margins = 3 },
            hover   = { image = root .. "/textures/button_hover.png",  margins = 3 },
            focused = { image = ..., margins = { 3, 3, 4, 4 } },
            -- region = { x, y, w, h } recorta um sprite dentro de um atlas / ignora transparência
        },
    },
    styles = { button = { skin = "button" } },               -- o estilo aponta para a skin
}
```

- O estado da skin usa o mesmo vocabulário e a mesma prioridade dos estilos; sem skin para o estado, vale `normal`. `theme:getSkin(nome, estados)` devolve um `NinePatch` (imagens carregadas uma vez e guardadas no tema; `theme:clearSkinCache()` as descarta; `Theme.loadImage` é o carregador, com filtro `nearest`).
- Widgets não conhecem skins: chamam `Style.drawBackground(el, r, x, y[, w, h])`, que desenha a skin do estilo (propriedade `skin`) ou, sem ela, `bg`/borda/`radius`. Um tema sem arte continua funcionando e a precedência desta página vale também para `skin`.
- Atlas: skins com `region` de uma mesma imagem compartilham a textura (o tema guarda as imagens por caminho). O `sproutlands` recorta tudo de `Sprite sheet for Basic Pack.png` (e a janela de `Setting menu.png`) com `rect(x, y, w, h, margens)`; as coordenadas foram extraídas por componentes conexos da imagem e conferidas em ampliações com grade.
- Caminhos de imagem e de fonte (`fontPath` em `styles.default`) são escritos no manifesto a partir de `root`, sem magia do carregador.
- Preencher uma skin nova é só acrescentar entradas ao manifesto; nenhum código de widget muda.
- Estado composto: `disabledChecked` (desativado + marcado) é uma chave de skin própria, consultada antes da prioridade normal (sem ela, `disabled` vence `checked`).
- Skins de partes: além de `skin`, alguns widgets leem propriedades de estilo que nomeiam skins extras, via `Style.drawSkin` (esticada) e `Style.drawIcon` (tamanho original, centralizada). Sem a propriedade, o widget desenha com cores como antes.

| Estilo | Propriedades |
|---|---|
| `toggle` | `skin` (estados `normal`, `checked`; trilho e botão fazem parte da imagem; a altura é `indicatorSize` e a largura segue a proporção da imagem) |
| `checkbox`, `radio` | `skin` (estados `normal`, `checked`, `disabled`, `disabledChecked`; a marca pode fazer parte da imagem), `indicatorSize`; `markSkin` (checkbox: ícone desenhado por cima quando marcada, com ou sem `skin` da caixa), `markCircle` (radio: com skin, desenha um círculo `mark` por cima quando marcado) |
| `slider` | `trackSkin`, `thumbSkin` (+ `thumbWidth`/`thumbHeight`), `fillSkin` + `fillInset` (preenchimento sobre a trilha) |
| `progress` | `skin` (fundo), `fillSkin`, `fillInset` (recuo do preenchimento), `fillTile` (ladrilha a imagem em vez de esticar) |
| `scrollbar` | `parts = { vertical = {...}, horizontal = {...} }` com `track`, `thumb`, `dec`, `inc` (nomes de skins) |
| `dropdown` | `skin`, `arrowSkin` (botão da seta, tamanho original) |
| `tree` | `arrowSkin` (expandido), `arrowCollapsedSkin` |
| `tabs` | `bodySkin` (corpo), `tabSkin` (abas; a ativa avança 2 px sobre o corpo) |
| `menu`, `list` | `skin` |
| `spinbox` | `skin` (campo, herdado de `input`), `spinSkin` (os dois botões empilhados, tamanho original), `spinWidth`, `spinInset`; `spinSplit = true` põe um botão em cada ponta (`spinDecSkin` à esquerda, `spinIncSkin` à direita; use `padding` ≥ `spinWidth + spinInset`) |
| `textarea` | estilo da `TextArea` (herda de `input` no classic; pode ter `skin` própria) |
| `titlebar` | `skin` (estados `normal`/`checked` = ativa), `height`, `padding`; barra flutuante: `floatOffset` (px que o banner avança acima da janela; só no estado normal) e `floatMinWidth` — o banner é centralizado, com a largura do título, e os botões ficam soltos no canto superior direito; a janela deixa de recortar os filhos (o conteúdo recorta a si mesmo) e `moveToGlobal` mantém o banner visível |
| `button` | `glowSkin` (+ `glowColor`, `glowAlpha`, `glowSpeed`): degradê desenhado sobre o fundo, com opacidade `glow` (0..1) que sobe e desce gradualmente com o hover (`glowSpeed` = unidades por segundo; `glowSkin = false` desliga, como no `dropdown` e no `titlebarButton`) |
| `dropdown` (texto) | `arrowText`, `arrowTextOpen`: glifo da seta quando não há `arrowSkin` (ex.: `"+"` / `"-"`) |
| `titlebarButton` | `closeSkin` (o botão fechar inteiro; estados `normal`/`hover`/`pressed`) |

Máscara: uma skin com `mask = true` trata a imagem como máscara, com a luminância virando alfa e o RGB mantido (arte em tons de cinza sobre preto, sem canal alfa; é o caso dos `.bmp` do `cs2d`). `Theme.loadImage(path, mask)` recebe o flag; a textura mascarada é guardada separada da normal. O `cs2d` usa `gui_shade.bmp` (degradê) como `glowSkin` e um ícone de `gui_icons.bmp` (grade 16x16, via `region`) como botão fechar e como marca do checkbox; janela translúcida/arredondada é só `bg` com alfa e `radius` no estilo `window` (o conteúdo ainda recorta em retângulo, por isso `padding`).

Limites atuais: o 9-patch só estica (o ladrilhamento existe só no `fillTile` da barra de progresso); as margens de conteúdo (`content_margin_*`) não são modelados (use `padding` no estilo); sprites sem widget correspondente ficam sem uso (`hslider_tick`, `vslider_slider`, `vslider_grabber`, `vslider_tick`: não há marcas de slider nem slider vertical); o `sproutlands` mapeia button, input, panel, window, tabs, checkbox, radio, toggle, slider, progresso, dropdown (seta), list, menu e botão fechar (sem scrollbar, tree e spinbox: não há arte equivalente, ficam com as cores do tema); no slider e na barra de progresso o preenchimento é uma cor (`fill`), pois o pack só tem um preenchimento de 2 px; a atribuição das 3 colunas de botões aos estados normal, hover e pressionado é uma suposição pela aparência; a fonte do pack só tem maiúsculas sem acentos, então o tema usa a Jersey 10 (OFL, `assets/fonts`).
