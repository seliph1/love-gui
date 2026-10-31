# Widgets básicos (Fase 6)

Todos derivam de `GUI.Widget` (um `Element` com construtor por classe). Criação:
`GUI.Button.new({ text = "OK", x = 10, y = 10, w = 80, h = 28 })`; as props são copiadas para o objeto.
Todos aceitam as props de `Element` (`x, y, w, h, visible, enabled, style, layoutProps, ...`).

## Convenções comuns

- **Estilo:** cada classe tem um `styleName` (`button`, `checkbox`, ...) resolvido pelo tema; `el.style = { ... }`
  sobrescreve por instância (precedência em `themes.md`). Estados visuais: `hover`, `pressed`, `checked`,
  `focused`, `disabled`.
- **Eventos semânticos** (não sobem para o pai): `"action"` (Button) e `"change"` com `ev.value`
  (Checkbox, Radio, Toggle, Slider). Registre com `el:on("change", fn)`.
- **Desativado:** `setEnabled(false)` — não recebe eventos, logo nunca dispara `action`/`change`; métodos
  programáticos de ação (`activate`, `toggle`) também são ignorados. `setChecked`/`setValue` por código continuam
  funcionando (com `silent = true` não disparam `change`).
- **Tamanho:** sem `w/h` o widget fica com o tamanho pedido (0). Use `layoutProps = { width = "auto", height = "auto" }`
  para medir o conteúdo (texto + padding). Em Flex coluna com `align = "stretch"` (padrão) a largura é esticada.
- **Teclado:** widgets interativos são `focusable`; Enter/Espaço ativam botões, Espaço alterna checkables,
  setas/Home/End ajustam o Slider. A navegação por Tab é da Fase 11.

## Catálogo

| Widget | Props principais | Eventos / métodos |
|---|---|---|
| `Container` | `clipChildren` (padrão `true`), `transparent`, `overflow`/`overflowX`/`overflowY` (ver `layouts.md`) | `setLayout`, `add`, `setOverflow`, `scrollTo`, `scrollIntoView` |
| `Label` | `text`, `align`, `wrap`, `markup` | `setText`, `setMarkup`. Transparente ao mouse. Com `markup = true` o texto aceita `[color=#f80]..[/color]` (hex `#rgb`/`#rrggbb`/`#rrggbbaa` ou nome), aninhável; `[[` é um `[` literal; tags inválidas ficam como texto. Só cor por enquanto (sem negrito/itálico/links) — ver `render/markup.lua` |
| `Separator` | `vertical`, `thickness` (1) | Transparente ao mouse |
| `Button` | `text`, `align`, `icon`, `iconPosition`, `iconSize` | `"action"`, `setText`, `activate()` |
| `Checkbox` | `text`, `checked` | `"change"`, `setChecked(v, silent)`, `toggle()` |
| `Radio` | `text`, `checked`, `group` | Como Checkbox; marcar desmarca os irmãos do mesmo `group`; clicar no marcado não desmarca |
| `Toggle` | `text`, `checked` | Como Checkbox (interruptor) |
| `Image` | `image` ou `path`, `shader` + `uniforms` (tabela ou função; `time` e `size` automáticos), `filter` (`linear`/`nearest`), `region` (`{x,y,w,h}`), `fit` (`stretch`/`contain`/`cover`/`none`), `align` (`center`/`start`/`end`), `tint` | `setImage`, `setRegion`. Tamanho padrão = o da imagem (ou da `region`); `cover` e `none` recortam o excesso. Transparente ao mouse |
| `ProgressBar` | `value`, `min` (0), `max` (1), `lerp` (velocidade da suavização; `true` = 8, `nil` = sem suavização) | `setValue`, `setLerp`, `getFraction()` (usa o valor suavizado `shown`). Não interativa |
| `Slider` | `value`, `min` (0), `max` (1), `step` | `"change"`, `setValue(v, silent)`. Arraste com captura do mouse |
| `Tooltip` | `text`, `delay` (0.5 s) | `Tooltip.attach(alvo, texto, { delay })` |
| `Toast` | `text`, `kind` (`info`/`success`/`warning`/`error`), `duration` (3 s; 0 = até clicar), `position` (`bottom-right`, `top-left`, `top`…), `maxWidth` (320) | `Toast.show(ctx, texto, opts)`, `dismiss()`, `"dismiss"`. Fade, empilha por posição, pausa sob o cursor, some ao clicar. Estilo `toast` (cores por `kind`) |
| `TextInput` | `text`, `placeholder`, `readOnly`, `password`, `maxLength`, `filter` | `"change"` (`ev.text`), `"submit"` (Enter), `getText`, `setText(t, silent)`, `insert`, `selectAll`, `getSelectedText` |
| `TextArea` | Como TextInput + `rows` (4), `wrap` (true) | Enter insere quebra de linha (sem `"submit"`); rolagem vertical (roda do mouse) |
| `CodeEditor` | Como TextInput + `language`, `lexer`, `showLineNumbers` (true), `tabSize` (4), `autoIndent` (true), `highlightCurrentLine` (true) | Realce de sintaxe, sem quebra de linha. `setLanguage`, `getLanguage`, `toggleComment`; Tab/Shift+Tab, Enter com recuo, Ctrl+/. Ver [syntax.md](syntax.md) |
| `SpinBox` | `value`, `min` (0), `max` (100), `step` (1), `decimals` (do `step`) | `"change"` (`ev.value`); `getValue`, `setValue(v, silent)`, `setRange`, `commit` |

### SpinBox

Campo numérico (um `TextInput`) com dois botões à direita. O texto digitado só vira valor ao confirmar (Enter, perda de foco, setas ou botões): é convertido (aceita `,` decimal), ajustado a `step` a partir de `min` e limitado a `[min, max]`; texto inválido volta ao valor atual. Cima/Baixo somam/subtraem `step`, PageUp/PageDown 10 passos, a roda do mouse faz o mesmo com o foco; os botões repetem ao segurar e capturam o mouse. Estilo `spinbox` (herda `input`): `spinWidth`, `spinInset`, `button`, `buttonActive`, `arrow` e, em temas com sprites, `spinSkin` (imagem dos dois botões empilhados). O `"change"` de texto do TextInput não é emitido. Sem sufixo/prefixo, sem arrastar o rótulo para ajustar e sem `wrap` (dar a volta nos limites).

## Ícones

`render/icons.lua` (`GUI.Icons`) resolve ícones por nome em atlas de sprites 16×16: `"accept_button"` (procura nos conjuntos de `Icons.order`) ou `"conjunto:nome"` (`"food:Apple"`). Conjuntos embutidos: `fatcow` (Farm-Fresh Web Icons, 3935 ícones, CC BY 3.0 — veja `CREDITS.md`) e `food`; os índices estão em `assets/icons/*.lua`. `Icons.register(nome, { index = tabela|"módulo", image = "arquivo.png" })` adiciona outros, `Icons.has/size(ref)` consultam.

- `Renderer:icon(ref, x, y [, size [, color]])` desenha (textura e quads em cache por renderer; escala inteira mantém a pixel art nítida). Devolve `false` se o ícone não existe.
- `Button`: `icon`, `iconPosition = "left"|"right"`, `iconSize`, `setIcon()`; estilo `iconGap` (4). Sem `text` vira botão só de ícone. Desativado, o ícone fica semitransparente.
- `Menu`/`MenuBar` (itens): `{ text = "Abrir", icon = "folder" }`, `iconSize` opcional. O ícone ocupa a coluna do marcador (que alarga sozinha) e substitui o `checked`.

- `Renderer:iconText(ref, texto, x, y, w, h, align, cor, fonte [, size [, gap [, iconColor]]])`: ícone + texto como um bloco alinhado (sem ícone válido, igual a `printIn`). É o que os widgets abaixo usam; o espaço entre os dois é o estilo `iconGap` (4).
- `Label`: `icon`, `iconSize`, `setIcon()` (ignorado com `wrap` ou `markup`).
- `List`: `item.icon` (itens-tabela) ou `getIcon(item)`.
- `Tree`: `node.icon`, depois da seta de expandir.
- `Table`: coluna com `icon = function(row) return "nome" end` (por célula) e `headerIcon = "nome"` (no título).
- `Tabs`: `addTab(título, conteúdo, índice, ícone)` e `setTabIcon(i, ícone)`; o ícone alarga a aba. Aba desativada deixa o ícone semitransparente.
- `Window`: `icon`/`iconSize` e `setIcon()` na barra de título (a barra padrão tem 22 px; o ícone de 16 cabe).

- `Checkbox`/`Radio`/`Toggle`: `icon`, `iconSize`, `setIcon()`, entre o indicador e o texto.
- `Dropdown`/`ComboBox`: opções `{ text = "Maçã", icon = "food:Apple" }`. O `Dropdown` mostra o ícone da opção escolhida no campo e na medida de largura; o `ComboBox` (campo editável) só o mostra na lista.
- `Accordion`: `addSection(título, conteúdo, { icon = "folder" })` e `setIcon(i, ícone)`.

## Texto e edição (Fase 8)

`TextInput`/`TextArea` mostram barras de rolagem sozinhas quando o texto excede a área (horizontal em linha única/sem quebra, vertical em multilinha); `scrollbars = false` as desativa, `scrollbarButtons = true` liga as setas, estilo `scrollbarSize` (12).

`TextInput`/`TextArea` usam `third-party/input.lua` (InputField, MIT) para cursor, seleção por
mouse (arraste, duplo clique = palavra, triplo = linha), Shift+setas, Ctrl+setas (palavra),
Home/End, Backspace/Delete, Ctrl+Z/Ctrl+Y (histórico), Ctrl+A e **Ctrl+C/X/V com o clipboard do
sistema**. O widget cuida do estilo (estilo `input`: `bg`, `fg`, `selection`, `placeholder`,
`padding`, `fontSize`), do clipping da área de conteúdo, do foco e do cursor piscante.

- Chame `love.keyboard.setKeyRepeat(true)` para repetir Backspace/setas ao manter a tecla.
- Unicode: o texto é UTF-8 e o cursor/Backspace/`maxLength` operam por caractere (code point).
  Combinações de vários code points (emoji com modificadores, acentos combinantes) contam como
  vários caracteres. Não há desenho de texto bidirecional.
- Entrada de texto do sistema: o campo chama `love.keyboard.setTextInput(true, x, y, w, h)` ao
  receber foco e `setTextInput(false)` ao perdê-lo (necessário no LÖVE 12 e abre o teclado virtual
  em dispositivos móveis). O retângulo informa ao SO onde posicionar a janela do IME; ele é enviado
  só ao ganhar foco, então não acompanha o campo se a janela for movida com o foco mantido.
  A composição (pré-edição) em si depende do SO/LÖVE e não foi testada.
- Mouse: só o botão esquerdo seleciona. Sem menu de contexto.

## Estilos do tema usados

`checkbox`/`radio`/`toggle` (`bg`, `mark`, `knob`, `indicatorSize`), `slider` (`bg`, `fill`, `thumb`,
`trackHeight`, `thumbWidth`, `thumbHeight`), `progress` (`bg`, `fill`), `separator` (`fg`), `tooltip`, além de
`panel`, `label` e `button`. Definidos em `themes/classic.lua`; dark/light herdam.

## Criar um widget próprio

```lua
local MyWidget = GUI.Widget:extend()
MyWidget.styleName = "button"            -- ou um estilo novo adicionado ao tema
function MyWidget:measureSelf() return self:measureText(self.text) end -- usado por "auto"
function MyWidget:drawSelf(r, x, y)      -- (x, y) globais; use r:* e self:getStyle(...)
    GUI.Style.drawBackground(self, r, x, y)
end
function MyWidget:handleEvent(ev) end    -- mouse/teclado; use self:emit("change", { value = v })
```

## Limitações conhecidas

- Slider só horizontal.
- Tooltip é filho da raiz: se a raiz tiver um engine de layout que reposiciona filhos, o tooltip também é afetado.
- Skins dos temas com sprites (`cs2d`) só existem para `button`; os demais usam `bg`/borda do estilo.
- Foco visual: cor da borda (`focused`) e, após uso do teclado, um contorno (`focusColor`). Ver `docs/keyboard.md`.

## Janelas (Fase 7)

`gui:createWindow({ title, x, y, w, h })` cria uma `Window` no `WindowManager` do contexto
(`gui:getWindowManager()`, criado no primeiro uso acima dos filhos atuais da raiz; o que for
adicionado à raiz depois, como tooltips, fica acima das janelas).

- `win:add(child)` adiciona ao conteúdo (`win.content`, um Container recortado que aceita
  `setLayout`). `win.titlebar`, os botões e as alças são internos.
- Ordem visual = ordem dos filhos do gerenciador (último = frente). Clicar em qualquer parte da
  janela a ativa e a traz para a frente; um handler que chame `stopPropagation()` em `mousedown`
  impede isso.
- Janela ativa, foco de teclado e captura do mouse são independentes. Ativação: `win:activate()`,
  `win:isActive()`, `manager:getActive()`; eventos `activate`/`deactivate`.
- **Arraste** pela barra de título (captura do mouse, sem saltos); mantém ao menos 40 px da barra
  dentro da área do gerenciador.
- **Redimensionamento** por 8 alças invisíveis (bordas de `resizeGrip` px, padrão 5; cantos 2×) que
  ficam sobre o conteúdo. Limites `minW` (100), `minH` (barra + 20), `maxW`, `maxH`; valem também para
  `win:setSize` no estado normal. Arrastar a borda oeste/norte mantém o lado oposto parado e a barra
  não sobe além de `y = 0`. O cursor muda de forma sobre as alças (cursores do sistema do LÖVE).
- **Estados:** `win.state` = `"normal" | "maximized" | "minimized"`; `maximize()`, `minimize()`,
  `restore()`, `toggleMaximize()`, `toggleMinimize()`, `setState(s)`; evento `statechange`
  (`ev.state`). Maximizada ocupa toda a área do gerenciador e a acompanha ao redimensionar a tela;
  minimizada recolhe à barra de título (não há barra de tarefas). Duplo clique na barra alterna
  maximizar/restaurar. Minimizar uma maximizada volta antes ao tamanho normal.
- **Botões da barra:** minimizar, maximizar/restaurar e fechar (`titlebarButton` no tema). Props
  `closable`, `minimizable`, `maximizable`, `resizable` (padrão `true`; maximizar exige `resizable`).
- `win:close()` dispara `close` (cancelável com `preventDefault()`) e destrói a janela; a mais à
  frente que restar (visível) é ativada. `win:destroy()` direto faz o mesmo sem o evento.
- **Modal:** `createWindow({ ..., modal = true })` ou `win:setModal(true|false)` /
  `manager:showModal(win)` / `hideModal(win)`; `win:isModal()`, `manager:getModal()`. Um `Backdrop`
  (véu `{0,0,0,0.45}`, filho do gerenciador logo abaixo da janela) cobre a área e bloqueia
  hover/cliques/roda nas janelas de trás; só a modal pode ser ativada e janelas criadas depois ficam
  atrás do véu. Modais empilham (a mais nova fica por cima; ao fechá-la, a anterior volta a ser a
  ativa). Ao abrir, o foco vai para o primeiro focável da modal; ao fechar, volta ao foco anterior.
  Clique no véu dispara `outsideclick` na janela (não muda o foco), útil para fechar com clique fora.
  Tab já fica dentro da janela (escopo). Popups (Menu, Dropdown, Tooltip) abertos de dentro da modal
  funcionam, pois ficam acima do gerenciador. Elementos fora do gerenciador (ex.: o `form` do demo,
  filho direto da raiz) **não** são bloqueados.
  O teclado também não é bloqueado globalmente: atalhos de `ctx.keyboard:bind` sem `scope` disparam
  mesmo com a modal aberta (use `scope = modal` ou teste `manager:getModal()` no callback). Não há
  helper de diálogo de confirmação; monte-o com `createWindow({ modal = true })` como no demo.
- Estilos: `window` (`resizeGrip`), `titlebar` (a barra ativa usa o estado `checked`) e `titlebarButton`.

Limitações: nos temas com sprites (`cs2d`) a barra ativa e a inativa têm a mesma skin
(só há skin `normal` para `titlebar`); sempre-no-topo, barra de tarefas interna e
persistência de posição/tamanho ficam como extensões futuras; operação por teclado é da Fase 11.


## Widgets avançados (Fase 9)

Todos seguem as convenções dos widgets básicos: `Classe.new(props)`, estados visuais do tema,
eventos semânticos que não sobem (`change`, `activate`, ...) e nada de ação quando desativados.

### Scrollbar
`GUI.Scrollbar.new({ vertical = true, total, page, value, step, buttons = true })`. `buttons` liga/desliga os botões de seta nas pontas (um clique rola `step`; segurar repete); estilo `button`, `buttonActive`, `arrow`. `total` = tamanho do conteúdo,
`page` = tamanho visível, `value` = deslocamento (0..total-page). Arraste do polegar com captura do
mouse, clique no trilho rola uma página, roda do mouse. Evento `change` (`ev.value`).
`setRange(total, page)`, `setValue(v, silent)`, `isScrollable()`. Estilo `scrollbar`.

### List, Tree e Table (base `RowView`)
Widgets de linhas com altura fixa (`rowHeight`, estilo `rowHeight` ou fonte + 4), **virtualizados**
(só as linhas visíveis são desenhadas/consultadas) e com uma `Scrollbar` própria que some quando
tudo cabe. Roda do mouse, Home/End/PageUp/PageDown, ↑/↓ e Enter funcionam quando focados.

- **Seleção** por chave (não por posição): por padrão única; com `multiple = true`, Ctrl alterna,
  Shift seleciona intervalo, Espaço alterna e Ctrl+A seleciona tudo. `select(i, mode)`
  (`nil|"toggle"|"range"`), `clearSelection()`, `selectAll()`, `getSelectedIndex()`,
  `getSelectedIndices()`, `isSelected(i)`. Itens com `enabled = false` são pulados.
- **Eventos:** `change` (`ev.index`, `ev.indices`) quando a seleção muda; `activate` (duplo clique ou
  Enter, `ev.index`).
- Altere os dados pelos métodos (`setItems`, `addItem`, `removeItem`, `setNodes`, `setRows`,
  `addRow`, `removeRow`) ou chame `refresh()` depois de mexer direto nas tabelas; a seleção que deixa
  de existir é descartada (com `change`).
- Estilos `list` (base), `tree` e `table` (`extends = "list"`): `selection`, `selectionText`,
  `rowHover`, `rowDisabled`, `scrollbarSize`, `indent`, `headerBg`, `headerFg`.

**List** — `items` são strings ou `{ text, enabled, ... }`; `getText(item)` e
`renderItem(r, item, i, x, y, w, h, fg)` personalizam texto/desenho. `getItem`, `getSelectedItem`.

**Tree** — `nodes` = `{ text, children, expanded, enabled }`. Clique na seta (ou → / ←) expande e
recolhe; ← num nó fechado sobe ao pai; → num nó aberto desce ao primeiro filho. A seleção é por nó
(sobrevive a expandir/recolher; recolher um ancestral do selecionado move a seleção para ele).
`expand/collapse/toggle(node)`, `expandAll()`, `collapseAll()`, `selectNode(node)` (abre os
ancestrais), `getSelectedNode()`. Evento `toggle` (`ev.node`, `ev.expanded`).

**Table** — `columns = { { title, key, width, align, sortable, format } }`, `rows` (tabelas
indexadas por `key`). Colunas sem `width` dividem o espaço restante. Clicar no cabeçalho de uma coluna
`sortable` ordena (asc/desc) *sem* alterar `rows`; a seleção acompanha a linha. Evento `sort`
(`ev.column`, `ev.desc`); `getRow(i)` devolve a linha exibida (use-o com `ev.index`),
`getSelectedRow()`, `sortBy(coluna, desc)`.

### ListView
Contêiner com rolagem vertical para widgets arbitrários (List é orientada a dados; ListView, a
widgets). `view:addItem(child)` (= `view.content:add`); `content` é um Container com Flex em coluna
(props `gap`, `padding`; troque o engine com `view.content:setLayout`). A altura do conteúdo é a
medida do engine. `scrollTo(y)`, `scrollIntoView(child)`; mostra Scrollbar só quando não cabe.

### Menu
Menu suspenso/de contexto com submenus, separadores (`{ separator = true }`), atalhos
(`shortcut`, só texto), itens marcados (`checked`) e desativados.

```lua
GUI.Menu.show(gui, { { text = "Abrir", action = fn }, { text = "Mais", items = { ... } } }, x, y)
-- ou: local m = GUI.Menu.new({ items = ... }); m:popup(gui, x, y)
```
Enquanto aberto, o menu **captura o mouse e o teclado**: clicar fora o fecha e o clique é engolido
(nada recebe `click`); Esc fecha; ao fechar, o foco volta ao elemento anterior e a captura é
liberada. Escolher um item executa `item.action(item)` e dispara `select` (`ev.item`, `ev.index`);
`close` dispara sempre ao fechar. Teclado: ↑/↓/Home/End, → abre o submenu, ← volta, Enter/Espaço
escolhem. O menu se mantém dentro da tela (vira para cima/esquerda se faltar espaço) e rola com a
roda/teclado se passar de `maxHeight`. Fica como filho da raiz (acima de tudo) enquanto aberto.
Estilo `menu` (`checkColumn`, `itemHeight`).

### Dropdown
`GUI.Dropdown.new({ options = {...}, selected = 1, placeholder = "", maxHeight })`; opções são
strings ou `{ text, value, enabled }`. Clique/Enter/Espaço/Alt+↓ abrem um `Menu` com a opção atual
marcada; ↑/↓ trocam a opção sem abrir. Evento `change` (`ev.index`, `ev.item`, `ev.value`).
`setOptions`, `setSelected(i, silent)`, `getSelected()`, `getSelectedItem()`, `getValue()`,
`open()`, `close()`. Estilo `dropdown` (`extends = "button"`; herda skins de sprites).

### ComboBox
`GUI.ComboBox.new({ options = {...}, text = "", maxHeight, ...props do TextInput })`: um `TextInput`
com botão de seta que abre um `Menu` de opções (strings ou `{ text, value, enabled }`). Diferente do
`Dropdown`, o valor é o texto, então dá para digitar algo fora da lista. A seta ou ↓ abrem a lista
(com a opção igual ao texto marcada); escolher preenche o campo. Eventos: `change` (`ev.text`, também ao
escolher), `submit` (Enter) e `select` (`ev.index`, `ev.item`, `ev.value`, só ao escolher na lista).
`setOptions`, `getSelected()` (índice da opção igual ao texto, ou nil), `getValue()`, `open()`,
`close()`, `isOpen()`, mais `getText/setText` do TextInput. Estilo `combobox` (`extends = "input"`;
`arrowWidth`, `button`, `buttonActive`, `arrow`, `arrowPaint`/`arrowSkin`). Limitação: com a lista
aberta o `Menu` captura o teclado, então não se digita nela nem se filtra as opções enquanto se escreve.

### Tabs
`tabs:addTab("Título", conteudo)` devolve o elemento de conteúdo (um Container transparente se
omitido). Cada conteúdo é filho de `Tabs`, ocupa a área sob o cabeçalho e só o da aba selecionada
fica visível — todos mantêm o próprio estado. Clique no cabeçalho ou ←/→/Home/End trocam de aba
(desativadas são puladas). `removeTab(i [, destroy])`, `select(i)`, `getSelected()`,
`getContent(i)`, `setTitle`, `setTabEnabled`, `setTabClosable`, `closeTab`. Com `closable = true` cada aba ganha um botão × (estilo `closeSize`, `closeGap`, `closeHoverBg`; o botão do meio também fecha): evento `tabclose` (`ev.index`, cancelável com `preventDefault`; senão a aba é removida e o conteúdo destruído). Evento `change` (`ev.index`). Estilo `tabs`
(`tabBg`, `tabHoverBg`, `activeBg`, `tabHeight`).

### Carousel
`GUI.Carousel.new({ autoplay = false, interval = 4, loop = true, pauseOnHover = true, indicators = true, arrows = false, duration = 0.35 })`:
apresentação de slides. Cada `addSlide(el [, index])` é um elemento do tamanho da área visível; as
bolinhas (uma por slide, embaixo no centro) mostram a posição e levam ao slide ao clicar, e os
slides se arrastam para o lado (com resistência nas pontas; passou da metade ou um arremesso rápido
troca de slide, no máximo um por gesto). Com `autoplay` avança a cada `interval` segundos e, no
fim, volta ao primeiro (`loop`) ou para; pausa com o mouse em cima, durante o arraste e com
`pause()`, e qualquer troca manual reinicia a contagem. `select(i [, animated])`, `next()`, `prev()`,
`getIndex()`, `getCount()`, `getSlide(i)`, `removeSlide(i [, destroy])`, `play()`, `pause()`. Evento
`change` (`ev.index`). Teclado (focado): ←/→/Home/End. O arraste não rouba o mouse de botões ou
sliders dentro do slide. Estilo `carousel` (`barHeight`, `dotSize`, `dotGap`, `dotColor`,
`dotActiveColor`, `arrowBg`, `arrowFg`, `bg`). Usa `scrollX` do núcleo para deslocar a faixa.
Limitações: o autoplay volta ao início deslizando de volta (sem rotação infinita), um slide por
página (sem "peek" do vizinho) e a transição é sempre horizontal.

### GraphEditor
`GUI.GraphEditor.new({ gridSize = 24, snap = 0, minZoom = 0.25, maxZoom = 2, allowCycles = false, readOnly = false, types, compatible })`:
editor de grafos de nós (estilo Blender / Shader Graph). Os nós são dados, não elementos filhos
(rápido com muitos nós): `addNode({ id, title, x, y, w = 160, inputs, outputs, color, bodyHeight,
draw })`, com `x/y` em coordenadas do grafo e portas como nomes ou `{ name, type, multi }`.
`draw(r, node, x, y, w, h, zoom)` desenha o corpo extra do nó (altura `bodyHeight`), em pixels de tela.

Ligações vão de uma saída a uma entrada: `connect(fromId, fromPort, toId, toPort)` devolve a ligação
ou `nil, motivo` (`"type"`, `"cycle"`, `"exists"`, `"same"`, `"node"`, `"port"`); `canConnect` só
verifica. Tipos iguais ou `"any"` combinam (ou use `compatible(fromType, toType)`); a cor da porta e da
ligação vem do tipo (`types = { texture = { ... } }` troca). Uma entrada aceita uma ligação (a nova
substitui a antiga) salvo `multi = true`; uma saída aceita várias. Ciclos são recusados por padrão.

Mouse: arrastar de uma porta cria a ligação (de uma entrada ligada, pega a ponta e a move); arrastar
o fundo seleciona em caixa (Shift soma); botão do meio ou direito move a vista; a roda dá zoom no
cursor; clicar numa ligação a seleciona; clicar num nó o traz para a frente e arrastá-lo move toda a
seleção (`snap` arredonda a posição). Teclado (focado): Delete/Backspace remove a seleção, Ctrl+A
seleciona tudo, Home enquadra o grafo. `readOnly = true` mantém só a navegação (pan, zoom, seleção).

API: `removeNode`, `getNode`, `getNodes`, `getLinks`, `moveNode`, `disconnect(link)`, `select(id [, additive])`,
`selectAll`, `clearSelection`, `getSelection`, `deleteSelection`, `clear`, `setView(panX, panY, zoom)`,
`zoomAt(lx, ly, zoom)`, `fit([padding])`, `screenToGraph`, `graphToScreen`, `nodeHeight(node)`.
Eventos (não sobem): `connect`/`disconnect` (`ev.link`), `nodeadd`/`noderemove` (`ev.node`), `nodemove`
(ao soltar), `select` (`ev.selection`) e `linkrelease` (ligação solta no vazio: `ev.node`, `ev.port`,
`ev.output`, `ev.x`, `ev.y` no grafo — use para abrir um menu de criação de nó). Estilo `graph` (`bg`,
`gridColor`, `gridMajorColor`, `nodeBg`, `nodeBorder`, `nodeRadius`, `headerBg`, `headerFg`,
`selectedColor`, `boxFill`). Limitações: sem agrupamento/comentários nem reroute, sem minimapa, sem
desfazer, sem campos editáveis dentro do nó (o corpo é só desenho), seleção de ligação única, e o
texto some com zoom abaixo de 0,45.

### Accordion
`GUI.Accordion.new({ multiple = false, collapsible = true, duration = 0.18, gap = 0 })`: pilha de
seções recolhíveis; com uma só seção funciona como um *collapsible*. `acc:addSection(titulo, conteudo
[, { open, height, enabled }])` devolve o conteúdo (qualquer elemento), que fica num corpo recortado
que abre e fecha com transição de altura. A altura do corpo é `opts.height`, senão a medida do engine
de layout do conteúdo, senão a altura pedida do conteúdo. Sem `multiple`, abrir uma seção fecha as
outras; sem `collapsible`, a única seção aberta não fecha. `setOpen(i, open [, animated])`,
`toggle(i)`, `isOpen(i)`, `expandAll()` (só com `multiple`), `collapseAll()`, `getSection(i)`,
`getCount()`, `removeSection(i [, destroy])`, `setTitle`, `setSectionEnabled`. Evento `toggle`
(`ev.index`, `ev.open`) por seção que muda. Teclado (focado): ↑/↓/Home/End movem o cabeçalho ativo e
Enter/Espaço alternam (desativadas são puladas). A altura acompanha as seções: num pai com engine use
`layoutProps = { height = "auto" }`; com `h` fixo, o excedente é recortado. Estilo `accordion`
(`headerHeight`, `headerBg`, `headerHoverBg`, `bodyBg`, `borderWidth`, `borderColor`, `focusColor`).
Limitações: seta feita de retângulos (sem rotação animada), sem rolagem interna quando `h` é fixo e o
corpo é medido de novo a cada layout (barato para poucas seções).

### LogView
`GUI.LogView.new({ maxLines = 1000, autoScroll = true, showTime = false, levelColors = {...} })`: log de
texto rolável e virtualizado (sobre `RowView`, linhas de altura fixa, fonte monoespaçada). Cada entrada é
`{ text, level, time }`; texto com `\n` vira várias entradas. `log(text, level)` (nível padrão `"info"`)
e os atalhos `info/warn/error/success/debug`; `clear()`, `getEntries()`, `getText(level?)`,
`setMaxLines(n)`, `scrollToEnd()`. Passando de `maxLines`, as mais antigas são descartadas. Com
`autoScroll` o fim acompanha as novas linhas, a menos que o usuário tenha rolado para cima. Cores por
nível em `LogView.levelColors` (`warn`, `error`, `success`, `debug`, `input`; `info` usa a cor do
estilo). Seleção como na `List`; Ctrl+C copia as linhas selecionadas. Evento `log` (`ev.text`,
`ev.level`, `ev.count`). Estilo `log` (`extends = "list"`, fonte monoespaçada). Limitações: sem quebra de
linha (rola na horizontal; a largura máxima só diminui com `clear()`) e uma cor por entrada.

### Console
`GUI.Console.new({ prompt = "> ", maxLines, maxHistory = 100, showTime, echo = true, placeholder })`: um
`LogView` (`console.log`) mais um campo de comando (`console.input`). Enter ecoa a linha (nível
`"input"`), guarda no histórico (↑/↓ percorrem, preservando o rascunho) e executa. A primeira palavra é
o comando; o resto são argumentos separados por espaço (aspas agrupam). `register(name, fn, help)`
(`fn(args, console)`; o retorno é impresso e erros de Lua viram linhas `error`), `unregister`,
`execute(line)`, `print/info/warn/error/success/debug`, `clear()`, `getHistory/setHistory`,
`focusInput()`. Embutidos: `help` e `clear`. Evento `command` (`ev.line`, `ev.name`, `ev.args`,
`ev.known`). `GUI.Console.window(gui, { title, x, y, w, h, console = {...} })` cria a janela e devolve
`(janela, console)`. Limitação: sem autocompletar com Tab.

### Decisões e limitações da Fase 9
- Linhas de altura fixa (necessário para virtualizar sem medir tudo); sem linhas de altura variável.
- Table: sem redimensionar/reordenar colunas; texto recortado por coluna. Rolagem horizontal quando as colunas excedem a largura (roda com Shift ou `dx`, setas ←/→; `hscroll = false` desativa; colunas sem `width` têm `minWidth`, padrão 40). `RowView` oferece o hook `getContentFullWidth()` para outras subclasses.
- Tabs: quando as abas não cabem, o cabeçalho ganha setas nas pontas e rola com a roda do mouse (a aba selecionada é trazida à vista); sem botão de
  fechar por aba.
- Menu: sem `MenuBar` (abra um `Menu` sob um Button via `popup`), sem mnemônicos (Alt+letra) e sem
  ícones; o atalho (`shortcut`) é apenas exibido. Só um menu raiz aberto por vez.
- Seleção por arraste (rubber band) e arrastar-e-soltar não existem.
- Setas "v"/">" e a marca de item usam texto/quadrado, não ícones (dependem da fonte do tema; no
  tema win98css acentos como "Á" não existem na fonte e saem como quadrado).

## MenuBar

Barra horizontal de menus (`GUI.MenuBar`, estilo `menubar`). Cada entrada é `{ text, items, enabled, mnemonic }`;
`items` é uma lista de `GUI.MenuItem` ou uma função que a devolve (chamada a cada abertura, útil para itens
marcados). Clicar num título abre o `Menu` logo abaixo (clicar de novo fecha); com um menu aberto, passar o
mouse sobre outro título ou usar Esquerda/Direita troca de menu. O foco anterior é devolvido ao fechar e o
clique no título não tira o foco do campo que o tinha. Eventos: `open` (`ev.index`) e `close`. API: `setMenus`,
`open(i)`, `close()`, `isOpen()`, `openByMnemonic(key)` (ligue a um atalho `alt+a`). `Menu` ganhou os ganchos
`outsideMove` e `sideNav`, usados pela barra. Limitações: Alt sozinho não ativa a barra; títulos que não cabem
na largura são cortados.

## FileDialog

`GUI.FileDialog.show(gui, opts)` abre uma janela modal para `mode = "open" | "save" | "directory"` e devolve a
`Window`, que emite `select` (`ev.path`) ou `cancel` (uma vez). Opções: `title`, `dir`, `name`, `filters`
(`{ name, patterns }`), `fs`, `onSelect`, `onCancel`, `confirmOverwrite`, `showHidden`, `w`, `h`. Duplo clique
numa pasta entra nela, num arquivo confirma; em "save" a extensão do filtro (`*.ext`) é acrescentada e
sobrescrever pede confirmação. O acesso a arquivos passa por um adaptador `{ list(dir), exists(path) }`;
`FileDialog.loveFs(root, impl)` é o padrão (`love.filesystem`, só diretório de dados e pasta do jogo). Para
pastas do sistema, escreva um adaptador sobre nativefs/lfs. Auxiliares puros: `join`, `parent`, `normalize`,
`matches`, `entries`. Limitações: sem atalhos de pastas, sem seleção múltipla, sem criar pasta.
