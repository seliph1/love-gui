# Layouts

Sem engine, os filhos mantêm `x, y, w, h` como definidos (posicionamento manual). Um container
pode receber um engine que calcula a caixa dos filhos visíveis:

```lua
local GUI = require("love-gui")
local Flex = GUI.layout.Flex

panel:setLayout(Flex.new({ direction = "column", gap = 6, padding = 8 }))
panel:add(header)                                   -- altura própria (h = 30)
panel:add(content); content:setLayoutProps({ grow = 1 })
panel:add(footer)
```

Atalhos equivalentes (o engine é criado com `Engine.new(opts)`; `setLayout` devolve o próprio
elemento): `panel:setLayout("flex", { ... })` ou `panel:flex({ ... })`. Os nomes aceitos são
`"flex"`, `"grid"`, `"anchors"` e `"absolute"` (também `panel:grid{}`, `panel:anchors{}`,
`panel:absolute{}`); engines próprios continuam sendo passados como objeto.

Configuração do **container** fica no engine; configuração de cada **filho** fica em
`child.layoutProps` (ou `child:setLayoutProps{...}`, que invalida o layout). Depois de mudar
campos do engine, chame `container:invalidateLayout()`.

## Tamanho

- `el:setSize(w, h)` define o tamanho **pedido**. O layout pode sobrescrever `el.w/h`, mas o
  pedido é preservado (`_prefW/_prefH`), então redimensionar o pai de volta reproduz o mesmo
  resultado. **Use `setSize`, não atribua `el.w` diretamente.**
- `layoutProps.width/height`: número (fixo) ou `"auto"` (mede o conteúdo: `measureSelf()` do
  elemento ou `engine:measure`, incluindo padding).
- `minW/maxW/minH/maxH`: limites; se conflitarem, o mínimo vence.
- `el:getPreferredSize()` devolve o tamanho desejado já limitado.
- Filhos invisíveis não participam. Posições e bordas são arredondadas para pixels inteiros
  (pelas bordas, sem frestas entre vizinhos).

## Engines

| Engine | Uso |
|---|---|
| `Absolute` | Mantém `x, y`; só ajusta tamanho de quem tem `layoutProps`. Mede o envelope dos filhos. |
| `Anchors` | `layoutProps.anchors = {left, top, right, bottom}` (px até a borda). Duas âncoras opostas esticam; uma mantém o tamanho; nenhuma mantém a posição. Opção `padding`. |
| `Flex` | Opções: `direction` (`"row"`/`"column"`), `gap`, `padding`, `justify` (`start/center/end/between/around`), `align` (`start/center/end/stretch`, padrão `stretch`), `wrap` (`true`/`"wrap"`: quebra em novas linhas, ou colunas em `column`, quando o filho não cabe; padrão sem quebra), `crossGap` (espaço entre linhas, padrão `gap`) e `alignContent` (`start/center/end/stretch`, posição das linhas no eixo cruzado, padrão `start`). Com `wrap`, `grow`/`shrink`/`justify` valem por linha e `align` age dentro da altura da linha; um filho maior que a linha fica sozinho e encolhe. Com altura automática, o container mede as linhas usando a largura atual. Filho: `grow`, `shrink` (padrão 1), `alignSelf`, `margin`. |
| `Grid` | Opções: `columns`, `rows`, `gap`/`colGap`/`rowGap`, `padding`. Trilhas: número, `"auto"`, `"Nfr"`. Filho: `col`, `row`, `colSpan`, `rowSpan`, `halign`/`valign`, `margin`. |

`padding` e `margin` aceitam número ou `{left, top, right, bottom}`.

## Modelo de caixa

`w`/`h` de um elemento é sempre a caixa externa (como `box-sizing: border-box`; não há `content-box`).
De fora para dentro: **margem** (fora de `w/h`, aplicada pelo layout do pai), **borda**, **padding**, **conteúdo**.

| Propriedade | Onde | Efeito |
|---|---|---|
| `borderWidth` | elemento | Reserva espaço dentro do container e recorta os filhos (`clipChildren`, hit-test) por dentro da borda. Também é o `borderWidth` desenhado (precedência de estilo da instância). |
| `padding` | elemento | Espaço entre a borda e os filhos. Tem precedência sobre o `padding` do engine (que continua valendo como atalho). |
| `margin` | elemento | Espaço externo; tem precedência sobre `layoutProps.margin`. Vale em Flex, Grid e Anchors (afasta o filho de cada âncora declarada); é ignorada no Absolute. |

API: `el:setPadding(v)`, `el:setBorderWidth(v)`, `el:setMargin(v)` (invalidam o layout),
`el:getInsets()` (borda + padding), `el:getContentRect()` / `el:getGlobalContentRect()` e `el:getClipRect()`.
`measure`/tamanho `"auto"` dos engines incluem borda e padding.

Limitações: bordas e paddings que vêm só do tema (`styles.panel.borderWidth`) continuam sem ocupar espaço
(só os valores definidos no elemento entram no layout, para não alterar interfaces existentes); sem colapso
de margens; em `overflow` rolável as barras ficam sobre a borda; widgets com padding interno de estilo
(Button, Dropdown...) esperam `padding` numérico.

### Flex

O tamanho base no eixo principal é o preferido. Sobra de espaço é dividida por `grow`; falta
de espaço encolhe por `shrink × base`; min/max travam o item e a diferença é redistribuída.
No eixo cruzado, `stretch` só vale se o filho **não** declara tamanho nesse eixo em
`layoutProps` (um `w`/`h` do construtor não impede o esticamento — declare
`layoutProps.height = n`, ou use `align = "start"`).

### Grid

Filhos sem `col/row` ocupam a primeira célula livre (ordem de leitura, preenchendo buracos).
Linhas além de `rows` são `"auto"`. Limitações: spans > 1 não contribuem para trilhas
`"auto"`; no modo de medição (`"auto"` no container), trilhas `fr` valem o maior preferido
dos filhos.

## Rolagem (`overflow`)

Equivalente ao `overflow` do CSS, num `Container` (inclusive `win.content`): `overflow =
"visible" | "hidden" | "auto" | "scroll"`, com `overflowX`/`overflowY` por eixo e
`container:setOverflow(x, y)` depois de criado. Em `"auto"`/`"scroll"` o engine de layout recebe o
tamanho do **conteúdo** no eixo rolável, `max(engine:measure(), área visível)`; assim os filhos não
são comprimidos pelo `shrink` do Flex: mantêm tamanho e posição relativa e o container ganha
barras (`auto`: só se não cabe; cada barra tira espaço do outro eixo). Sem engine, o conteúdo é a
caixa que envolve os filhos. `"hidden"` apenas recorta; `"visible"` é o padrão (o `Container`
continua recortando por `clipChildren`).

- A rolagem é `scrollX/scrollY`, um deslocamento que o núcleo aplica a posição global, desenho e
  hit-test dos filhos (`Element:getGlobalPosition`, `draw`, `Input:hitTest`). Qualquer elemento
  pode usá-lo; o `Container` calcula e limita os valores. Rolar não invalida o layout.
- API: `scrollTo(x, y)`, `scrollBy(dx, dy)`, `scrollIntoView(el)`, `getScrollRange()`; evento
  `"scroll"` (`ev.x`, `ev.y`).
- Roda: vertical; `Shift`+roda (ou container só com eixo X) rola na horizontal. No limite, o
  evento sobe para o pai rolável.
- As barras são filhos internos (`_barV`, `_barH`) com `layoutIgnore = true`, mantidos no topo.
  `layoutIgnore` vale para qualquer filho: o engine o ignora (como `position: absolute`).
- Muitos filhos: com `Container.indexThreshold` (64) filhos ou mais, o container indexa os filhos
  (`core/spatial.lua`, hash em grade, reconstruído a cada layout) e desenha e testa o mouse só nos
  que cruzam a área visível, mantendo a ordem de empilhamento. Enquanto o layout estiver sujo
  (filho movido/adicionado/removido), volta ao percurso completo, então é sempre correto;
  mudar `x/y/w/h` direto, sem `setPosition/setSize`, não invalida e deixa o índice defasado até
  o próximo layout. `update` não é filtrado. Medições em `docs/performance.md`.
- Limitações: as barras ficam sobre a borda do container (sem inset); foco por Tab não rola
  sozinho até o elemento (use `scrollIntoView`); `List`/`Tree`/`Table`/`ListView` mantêm a
  rolagem própria (virtualizada).

## Ciclo e invalidação

`Element:layout()` aplica o engine e depois `layoutSelf()`, de cima para baixo, só em
elementos sujos. Os engines usam `Element:_setBounds`, que **não** invalida os ancestrais
(o pai está no meio do próprio layout) e só suja o filho se o tamanho mudou — evita relayout
perpétuo. `setSize`, `add/remove`, `setVisible`, `setLayout` e `setLayoutProps` invalidam.

## Pendências

spans em trilhas `auto`, âncoras relativas (frações), margens negativas.
