# love-gui

Biblioteca GUI para LÖVE2D (Lua/LuaJIT). Estado: **0.0.1 — em desenvolvimento** (núcleo, entrada/eventos/foco, renderização com clipping, temas, layouts, widgets básicos e janelas). O plano e o progresso por fase estão em `AGENTS.md` na raiz do repositório.

## Requisitos

- LÖVE 12.0 (LuaJIT). Sem dependências externas.

## Uso

Copie a pasta `love-gui/` para o seu projeto e:

```lua
local GUI = require("love-gui")
local gui = GUI.new()

local box = GUI.Element.new({ x = 10, y = 10, w = 100, h = 50 })
gui:add(box)

function love.update(dt) gui:update(dt) end
function love.draw() gui:draw() end
function love.resize(w, h) gui:resize(w, h) end
```

Widgets personalizados derivam de `GUI.Element:extend()` e implementam `drawSelf`, `updateSelf`, `layoutSelf` e/ou `onDestroy`.

## Executar

Na raiz do repositório (onde estão `main.lua` e `conf.lua`):

```
love .            # demo
love . --test     # testes (encerra com código 0 se tudo passar)
love . --bench    # benchmark de layout/update/hit-test/draw (docs/performance.md)
# no demo, F12 liga o modo de depuração (docs/testing.md)
```

Em Windows, use `lovec.exe` para ver a saída dos testes no terminal.

## Estrutura

- `gui.lua` — ponto de entrada (`GUI.new`, widgets e layouts exportados).
- `core/` — `element.lua` (árvore), `context.lua` (raiz e ciclo de vida), `events.lua`, `input.lua`, `focus.lua`.
- `render/` — `renderer.lua` (primitivas, clipping, estado gráfico), `text.lua` (fontes e medição), `theme.lua`/`style.lua` (temas e resolução de estilo), `ninepatch.lua`.
- `layout/` — engines `absolute`, `anchors`, `flex`, `grid` (`docs/layouts.md`).
- `widgets/` — Container, Label, Button, Checkbox, Radio, Toggle, Slider, ProgressBar, Image, Separator, Tooltip, TextInput, TextArea (`docs/widgets.md`).
- `window/` — `WindowManager`, `Window`, barra de título, botões e alças (`docs/widgets.md`, seção Janelas).
- `themes/` — `classic`, `dark`, `light` `win98css/` (só código) e os pacotes com sprites `sproutlands/` (só o `theme.lua` é versionado) e `cs2d/` (só local, ignorado pelo git); a arte fica fora do repositório, ver `CREDITS.md`.
- `third-party/` — `input.lua` (InputField) e `bump.lua`.
- `testing/` — executor, asserções, `benchmark.lua` e as suítes (lista em `testing/init.lua`).
- `docs/architecture.md` — decisões arquiteturais; `docs/themes.md` — temas, estilos e 9-patch; `docs/layouts.md`; `docs/widgets.md` — widgets e janelas; `docs/testing.md` — testes e modo de depuração. `docs/tutorial.md` — tutorial passo a passo (instalação e primeira janela incluídas). `docs/events.md` — eventos, propagação e eventos de cada widget. `docs/editor.md` — autocompletar e tipos no VSCode/LuaLS (anotações LuaCATS).

## Entrada e eventos

Encaminhe os callbacks do LÖVE para `gui` (`mousemoved`, `mousepressed`, `mousereleased`, `wheelmoved`, `keypressed`, `keyreleased`, `textinput`; veja `main.lua`). Os de mouse retornam `true` se havia um elemento da GUI sob o cursor.

```lua
local b = GUI.Element.new({ x = 10, y = 10, w = 100, h = 40, focusable = true })
b:on("click", function(ev) print("clicou em", ev.lx, ev.ly) end)
b:on("keydown", function(ev) if ev.key == "return" then ev:stopPropagation() end end)
gui:add(b)
```

Eventos: `mousedown mouseup mousemove click wheel mouseenter mouseleave keydown keyup textinput focus blur`. Propriedades de elemento: `enabled`, `focusable`, `hittable`, `clipChildren`. Captura do mouse: `el:captureMouse()` / `el:releaseMouse()`. Detalhes em `docs/architecture.md`.

## Desenho

`drawSelf(r, gx, gy)` recebe o `Renderer` e a posição global:

```lua
local Panel = GUI.Element:extend()
function Panel:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, { 0.15, 0.15, 0.18 }, 4)
    r:border(x, y, self.w, self.h, { 0.4, 0.4, 0.5 })
    r:printIn("Título", x + 8, y, self.w - 16, 28, "left", { 1, 1, 1 }, r:getFont(14))
end
```

`clipChildren = true` recorta os filhos aos limites do elemento (aninhado). A GUI desenha em coordenadas globais e não usa `love.graphics.translate/scale/rotate`. Veja `docs/architecture.md` (decisões 16–21) e `third-party/` (InputField e bump).

## Referência da API

Resumo da API pública (versão `0.0.1`, que ainda pode mudar). Os campos de cada widget estão anotados em LuaCATS (`GUI.<Widget>Props`, ver `docs/editor.md`) e os detalhes ficam em `docs/widgets.md`. Convenções comuns:

- Construtores: `GUI.Widget.new({ ...props })`, com uma tabela de propriedades. `x, y` são locais ao pai e `w, h` é a caixa externa (borda incluída).
- Setters (`setText`, `setValue`, ...) invalidam o layout quando precisam. Os de valor aceitam `silent = true` para não disparar o evento.
- Mudanças disparam eventos semânticos (`change`, `action`, `select`, ...), registrados com `el:on(tipo, fn)` (`docs/events.md`).

### Módulo `GUI`

| Membro | Descrição |
|---|---|
| `GUI.new(opts)` | Cria um contexto. `opts`: `theme` (nome, definição ou `Theme`; padrão `"dark"`), `width`, `height` (padrão: janela do LÖVE), `renderer` |
| `GUI._VERSION` | Versão da biblioteca |
| `GUI.registerTheme(nome, def)` | Registra um tema para `GUI.new({ theme = nome })` e `gui:setTheme(nome)` |
| `GUI.Theme.list()`, `GUI.Theme.find(nome)` | Nomes de temas disponíveis; `find` explica quais arquivos faltam num pacote incompleto |
| `GUI.layout.Absolute/Anchors/Flex/Grid` | Engines de layout |
| `GUI.Element`, `GUI.Widget` | Bases para widgets próprios (`Element:extend()`) |
| `GUI.Keyboard`, `GUI.Navigation` | Atalhos e navegação por Tab |
| `GUI.Animation`, `GUI.Icons`, `GUI.Style`, `GUI.NinePatch`, `GUI.Debug`, `GUI.Syntax` | Animações (`Animation.easings`), ícones por nome, estilos, 9-patch, depuração e realce de sintaxe |

### Contexto (`gui = GUI.new(...)`)

| Membro | Descrição |
|---|---|
| `gui:update(dt)`, `gui:draw()` | Ciclo: entrada → update → animações → layout → draw |
| `gui:resize(w, h)` | Redimensiona a raiz (chame em `love.resize`) |
| `gui:mousemoved`, `mousepressed`, `mousereleased`, `wheelmoved`, `keypressed`, `keyreleased`, `textinput` | Encaminham os callbacks do LÖVE (mesmos argumentos). Devolvem `true` se a GUI consumiu o evento |
| `gui:add(el, index?)` | Acrescenta um elemento à raiz |
| `gui:createWindow(props)`, `gui:getWindowManager()` | Janelas (ver abaixo) |
| `gui:setTheme(tema)` | Troca o tema de toda a árvore |
| `gui:animate(alvo, props, opts)` | Anima campos numéricos e cores de um elemento (`opts`: `duration`, `delay`, `easing`, `onComplete`) |
| `gui:hitTest(x, y)` | Elemento sob um ponto global |
| `gui:setDebug(true \| opções)`, `gui:isDebug()` | Overlay de depuração |
| `gui:getRenderer()` | Renderer em uso (para widgets próprios) |
| `gui:destroy()` | Destrói a árvore |
| `gui.root`, `gui.theme`, `gui.keyboard`, `gui.focus` | Raiz da árvore, tema atual, atalhos e foco |

### Elemento (base de todos os widgets)

**Propriedades do construtor:** `x y w h`, `name`, `visible`, `enabled`, `focusable`, `hittable`, `clipChildren`, `opacity`, `padding` / `borderWidth` / `margin` (número ou `{ left, top, right, bottom }`), `style`, `styleName`, `layoutProps`, `layoutIgnore`, `focusScope`, `tabStop`, `focusRing`.

| Grupo | Métodos |
|---|---|
| Árvore | `add(child, index?)`, `remove(child)`, `removeFromParent()`, `destroy()`, `bringToFront()`, `sendToBack()`, `indexOf(child)`, `isDescendantOf(el)`, `getRoot()`, `getContext()`, `isDestroyed()` |
| Estado | `setVisible(v)`, `isShown()`, `setEnabled(v)`, `isEnabled()` |
| Geometria | `setPosition(x, y)`, `setSize(w, h)`, `getGlobalPosition()`, `getGlobalBounds()`, `toLocal(gx, gy)`, `containsGlobalPoint(gx, gy)`, `getInsets()`, `getContentRect()`, `getGlobalContentRect()`, `getClipRect()` |
| Caixa | `setPadding`, `setBorderWidth`, `setMargin` |
| Eventos | `on(tipo, fn)` (devolve `fn`), `off(tipo, fn)` |
| Foco e mouse | `focus()`, `blur()`, `isFocused()`, `captureMouse()`, `releaseMouse()` |
| Layout | `setLayout("flex" \| "grid" \| "anchors" \| "absolute" \| engine, opts)` (atalhos `flex`, `grid`, `anchors`, `absolute`), `setLayoutProps(props)`, `getPreferredSize()`, `invalidateLayout()` |
| Estilo e animação | `getStyle(prop, fallback)`, `animate(props, opts)` |

**Ganchos para subclasses:** `updateSelf(dt)`, `drawSelf(r, x, y)`, `drawOver`, `layoutSelf`, `measureSelf`, `handleEvent(ev)`, `onDestroy`, `onThemeChanged`.

### Layout

`container:setLayout("flex", opts)` no pai e `layoutProps = { ... }` no filho (`docs/layouts.md`).

| Engine | Opções do container | `layoutProps` do filho |
|---|---|---|
| `flex` | `direction` (`row`/`column`), `gap`, `padding`, `justify`, `align`, `wrap`, `crossGap`, `alignContent` | `grow`, `shrink`, `alignSelf` |
| `grid` | `columns`, `rows` (px, `"auto"`, `"1fr"`), `gap`, `colGap`, `rowGap`, `padding` | `col`, `row`, `colSpan`, `rowSpan`, `halign`, `valign` |
| `anchors` | — | `anchors = { left, top, right, bottom }` (px) |
| `absolute` | — | usa `x`, `y`, `w`, `h` do filho |

Comuns a todos: `width` e `height` (número ou `"auto"`), `minW`, `maxW`, `minH`, `maxH`, `margin`.

### Widgets

Propriedades principais (além das de `Element`), métodos e eventos de cada widget.

| Widget | Propriedades | Métodos | Eventos |
|---|---|---|---|
| `Container` | `transparent`, `overflow`, `overflowX`, `overflowY` (`visible`, `hidden`, `auto`, `scroll`) | `setOverflow`, `scrollTo`, `scrollBy`, `scrollIntoView`, `getScrollRange` | `scroll` |
| `Label` | `text`, `align`, `wrap`, `markup`, `icon`, `iconSize` | `setText`, `setIcon`, `setMarkup` | — |
| `Separator` | `vertical`, `thickness` | — | — |
| `Button` | `text`, `align`, `icon`, `iconPosition`, `iconSize` | `setText`, `setIcon` | `action` |
| `Checkbox`, `Radio`, `Toggle` | `text`, `icon`, `checked`; `Radio`: `group` | `setChecked(v, silent)`, `toggle`, `setText`, `setIcon` | `change` (`ev.value`) |
| `Slider` | `value`, `min`, `max`, `step` | `setValue(v, silent)`, `getFraction` | `change` |
| `ProgressBar` | `value`, `min`, `max`, `lerp` | `setValue`, `setLerp`, `getFraction` | — |
| `Image` | `image`, `path`, `filter`, `region`, `fit`, `align`, `tint`, `shader`, `uniforms` | `setShader` | — |
| `Tooltip` | `text`, `delay`, `target` | — | — |
| `Toast` | — | `GUI.Toast.show(gui, texto, { kind, duration, position, maxWidth })`, `dismiss` | `dismiss` |
| `TextInput` | `text`, `placeholder`, `readOnly`, `password`, `maxLength`, `filter` | `getText`, `setText(t, silent)`, `selectAll`, `getSelectedText`, `setReadOnly`, `setPlaceholder` | `change`, `submit` |
| `TextArea`, `CodeEditor` | como `TextInput`; `CodeEditor`: `language`, `lexer`, `showLineNumbers`, `tabSize`, `autoIndent` | como `TextInput` | `change` |
| `SpinBox` | `value`, `min`, `max`, `step`, `decimals` | `getValue`, `setValue(v, silent)`, `setRange` | `change` |
| `Dropdown`, `ComboBox` | `options` (`string` ou `{ text, value, enabled, icon }`), `selected`, `placeholder`, `maxHeight` | `setOptions`, `setSelected(i, silent)`, `getSelected`, `getValue`, `open`, `close` | `change`; `ComboBox` também `select`, `submit` |
| `List` | `items`, `multiple`, `rowHeight`, `getText`, `renderItem` | `setItems`, `addItem`, `removeItem`, `getItem`, `getSelectedItem` | `change`, `activate` |
| `Tree` | `nodes` (`{ text, children, icon }`), `indent` | `setNodes`, `selectNode`, `getSelectedNode`, `setExpanded`, `toggle` | `change`, `toggle`, `activate` |
| `Table` | `columns`, `rows`, `headerHeight` | `setRows`, `addRow`, `removeRow`, `setColumns`, `getRow`, `getSelectedRow` | `change`, `sort`, `activate` |
| `ListView` | `gap`, `padding` (contêiner rolável de widgets quaisquer) | `add` (herdado) | `scroll` |
| `Tabs` | `tabHeight`, `closable` | `addTab(título, conteúdo, índice?, ícone?)`, `removeTab`, `select`, `getSelected`, `getContent`, `setTitle`, `setTabIcon`, `setTabEnabled`, `closeTab` | `change`, `tabclose` |
| `Menu` | `items` (`{ text, shortcut, action, separator, enabled, checked, items }`), `minWidth`, `maxHeight` | `GUI.Menu.show(gui, items, x, y)`, `close` | `select`, `close` |
| `MenuBar` | `menus` | `setMenus`, `openByMnemonic(key)`, `isOpen`, `close` | `open`, `close` |
| `Accordion` | `multiple`, `collapsible`, `duration`, `gap` | `addSection(título, conteúdo, opts?)`, `setOpen(i, aberto, animado?)`, `toggle`, `expandAll`, `collapseAll`, `removeSection` | `toggle` |
| `Carousel` | `autoplay`, `interval`, `loop`, `pauseOnHover`, `indicators`, `arrows` | `select(i, animado?)`, `next`, `prev`, `pause` | `change` |
| `LogView` | `maxLines`, `autoScroll`, `showTime` | — | `log` |
| `Console` | como `LogView`, mais `prompt`, `maxHistory`, `echo` | `register(nome, fn, ajuda)`, `GUI.Console.window(gui, props)` | `command` |
| `GraphEditor` | `gridSize`, `snap`, `minZoom`, `maxZoom`, `allowCycles`, `readOnly`, `types`, `compatible` | nós e ligações como dados (`docs/widgets.md`) | `connect`, `disconnect`, `select`, `nodeadd`, `nodemove`, `noderemove`, `linkrelease` |
| `GUI.FileDialog.show(gui, opts)` | `mode` (`open`, `save`, `directory`), `title`, `dir`, `name`, `filters`, `fs`, `confirmOverwrite`, `showHidden`, `onSelect(path)`, `onCancel()` | devolve a `Window` do diálogo | — |

`List`, `Tree` e `Table` herdam de `RowView` (linhas de altura fixa, virtualizadas) e compartilham `select(i)`, `selectAll`, `clearSelection`, `getSelectedIndex`, `getSelectedIndices`, `setScroll`.

### Janelas

`gui:createWindow(props)` devolve uma `GUI.Window`. Propriedades: `title`, `icon`, `x y w h`, `minW minH maxW maxH`, `resizable`, `closable`, `minimizable`, `maximizable`, `modal`. Use `win:add(widget)` (vai para a área de conteúdo) e `win:setLayout(...)`.

| Método | Descrição |
|---|---|
| `setTitle(t)`, `setIcon(i)` | Barra de título |
| `setState("normal" \| "maximized" \| "minimized")`, `maximize()`, `minimize()`, `restore()`, `toggleMaximize()`, `toggleMinimize()` | Estado |
| `setModal(on)`, `isModal()` | Modal (véu que bloqueia as janelas de trás) |
| `close()` | Fecha; o evento `close` é cancelável com `ev:preventDefault()` |

Eventos da janela: `close`, `statechange` (`ev.state`), `outsideclick` (modal). O `WindowManager` (`gui:getWindowManager()`) dispara `activate` e `deactivate` e oferece `showModal`, `hideModal` e `getModal`.

### Teclado

```lua
local id = gui.keyboard:bind("ctrl+s", function(ev) save() end, { scope = win, repeatable = false })
gui.keyboard:unbind(id)
```

Tab e Shift+Tab percorrem os elementos com `focusable` (ordem da árvore, circular, delimitada por `focusScope`). `tabStop = false` tira um elemento da ordem. Veja `docs/keyboard.md`.

### Animações

```lua
el:animate({ x = 300, opacity = 0.5 }, { duration = 0.3, easing = "cubicOut", delay = 0, onComplete = fn })
```

Easings: `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut`. Animações de elementos destruídos são canceladas. Veja `docs/animation.md`.

### Temas e estilos

`GUI.new({ theme = ... })`, `gui:setTheme(nome)`, `GUI.registerTheme(nome, def)`, `GUI.Theme.list()`. Cores e métricas do tema são referenciadas por `"@token"` nos estilos (`bg = "@surface"`). Propriedades explícitas de `el.style` vencem as do estilo do tema (`el.styleName`). Veja `docs/themes.md`.

### Widgets personalizados

```lua
local Meter = GUI.Element:extend()
function Meter:drawSelf(r, x, y)            -- r: Renderer; x, y: posição global
    r:rect(x, y, self.w, self.h, self:getStyle("bg"))
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fg"))
end
local m = Meter:create({ w = 120, h = 12, value = 0.5 })
```

Construa subclasses com `Classe:create(props)`: `Element.new` sempre cria um `Element` puro. Os ganchos estão listados em "Elemento".

## Temas

```lua
local gui = GUI.new({ theme = "dark" })  -- classic | dark | light | win98css | cs2d | sproutlands | definição própria
gui:setTheme("light")
local bg = el:getStyle("bg")              -- instância (el.style) > tema (el.styleName) > fallback
```

Veja `docs/themes.md`. No demo (`love .`), o seletor da barra superior troca o tema.

## Janelas

```lua
local win = gui:createWindow({ title = "Editor", x = 40, y = 40, w = 320, h = 220, minW = 160 })
win.content:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 6, padding = 8 }))
win:add(GUI.Label.new({ text = "Olá", layoutProps = { height = "auto" } }))
win:on("close", function(ev) --[[ ev:preventDefault() cancela ]] end)
```

Arrastar pela barra, redimensionar por bordas/cantos, minimizar, maximizar (também por duplo clique na barra) e fechar. Ver `docs/widgets.md`.

## Créditos

Ícones do pacote Farm-Fresh Web Icons (FatCow, CC BY 3.0) e Pixel Food (Henry Software, CC0) — veja [CREDITS.md](CREDITS.md).
