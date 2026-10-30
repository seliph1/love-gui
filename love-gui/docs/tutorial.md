# Tutorial: do zero a uma interface completa

Este tutorial leva você de um projeto LÖVE vazio até uma pequena aplicação com janelas, formulário,
listas, menus, temas e animação. Cada passo é independente o bastante para ser copiado e executado.

Pré-requisitos: LÖVE 12.0 (LuaJIT) e noções básicas de Lua. Referências detalhadas ficam em
`docs/widgets.md`, `docs/layouts.md`, `docs/themes.md`, `docs/keyboard.md` e `docs/animation.md`.

## Sumário

1. [Instalação e primeira janela](#1-instalação-e-primeira-janela)
2. [Conceitos básicos](#2-conceitos-básicos)
3. [Widgets e eventos](#3-widgets-e-eventos)
4. [Layout automático](#4-layout-automático)
5. [Janelas](#5-janelas)
6. [Campos de texto](#6-campos-de-texto)
7. [Listas, tabelas, árvores e abas](#7-listas-tabelas-árvores-e-abas)
8. [Menus, dropdowns e avisos](#8-menus-dropdowns-e-avisos)
9. [Temas e estilos](#9-temas-e-estilos)
10. [Teclado](#10-teclado)
11. [Animações](#11-animações)
12. [Widget personalizado](#12-widget-personalizado)
13. [Depuração e testes](#13-depuração-e-testes)
14. [Autocompletar no editor](#14-autocompletar-no-editor)

---

## 1. Instalação e primeira janela

Copie a pasta `love-gui/` para a raiz do seu projeto:

```text
meu-jogo/
├── conf.lua
├── main.lua
└── love-gui/
```

`conf.lua` deve pedir LÖVE 12.0:

```lua
function love.conf(t)
    t.version = "12.0"
    t.window.resizable = true
end
```

`main.lua` — o mínimo para a GUI funcionar é criar um contexto e encaminhar os callbacks do LÖVE:

```lua
local GUI = require("love-gui")
local gui

function love.load()
    love.keyboard.setKeyRepeat(true) -- necessário para repetir Backspace/setas nos campos de texto
    gui = GUI.new({ theme = "dark" })

    local win = gui:createWindow({ title = "Olá", x = 40, y = 40, w = 280, h = 160 })
    win:add(GUI.Label.new({ text = "Primeira janela!", x = 12, y = 12, w = 200, h = 20 }))
end

function love.update(dt) gui:update(dt) end
function love.draw()
    love.graphics.clear(gui.theme:color("window"))
    gui:draw()
end
function love.resize(w, h) gui:resize(w, h) end

function love.mousemoved(x, y, dx, dy, istouch) gui:mousemoved(x, y, dx, dy, istouch) end
function love.mousepressed(x, y, b, istouch, presses) gui:mousepressed(x, y, b, istouch, presses) end
function love.mousereleased(x, y, b, istouch, presses) gui:mousereleased(x, y, b, istouch, presses) end
function love.wheelmoved(dx, dy) gui:wheelmoved(dx, dy) end
function love.keypressed(key, scancode, isrepeat) gui:keypressed(key, scancode, isrepeat) end
function love.keyreleased(key, scancode) gui:keyreleased(key, scancode) end
function love.textinput(text) gui:textinput(text) end
```

Rode com `love .`. Você já pode arrastar a janela pela barra, redimensioná-la pelas bordas, minimizar,
maximizar (também com duplo clique na barra) e fechar.

> Os handlers de mouse retornam `true` quando havia um elemento da GUI sob o cursor. Se o seu jogo
> também reage a cliques, use isso para ignorá-los quando a GUI os consumiu:
> `if gui:mousepressed(x, y, b) then return end`.

---

## 2. Conceitos básicos

**Árvore de elementos.** Tudo é um `Element` (ou uma subclasse, como `Button`). Cada elemento tem um
pai e filhos; `gui.root` é a raiz. O último filho é o que fica por cima.

```lua
parent:add(child)        -- adiciona ao topo (move se já tiver outro pai)
parent:remove(child)     -- desanexa sem destruir
child:destroy()          -- desanexa e destrói o elemento e os descendentes
child:bringToFront()
```

Adicionar um elemento a si mesmo ou a um descendente gera erro (a árvore nunca tem ciclos).

**Coordenadas.** `x, y` são sempre **locais ao pai**. `w, h` é a caixa externa (como
`box-sizing: border-box`). Para posições globais: `el:getGlobalPosition()`, `el:toLocal(gx, gy)`.

**Ciclo do quadro.** entrada → `update` dos elementos → animações → layout → `draw`. O layout só é
recalculado quando algo o invalida (mudar tamanho, adicionar filho, trocar tema…).

**Props no construtor.** Qualquer widget aceita as props de `Element` (`x`, `y`, `w`, `h`, `name`,
`visible`, `enabled`, `focusable`, `opacity`, `padding`, `margin`, `style`, `layoutProps`…) mais as
suas:

```lua
local b = GUI.Button.new({ x = 10, y = 10, w = 120, h = 28, text = "Salvar", enabled = false })
```

**Mudando propriedades depois.** Use os setters quando existirem (`setText`, `setSize`,
`setVisible`, `setEnabled`…), pois eles invalidam o layout. Atribuir `el.w = 100` direto não avisa a
árvore.

---

## 3. Widgets e eventos

### Eventos

Registre listeners com `on`. Eventos de entrada (`mousedown`, `mouseup`, `mousemove`, `click`,
`wheel`, `mouseenter`, `mouseleave`, `keydown`, `keyup`, `textinput`, `focus`, `blur`) **sobem** pela
árvore (*bubbling*). Eventos semânticos dos widgets (`action`, `change`, `submit`, …) vão só ao
próprio widget.

```lua
local ok = GUI.Button.new({ w = 100, h = 28, text = "OK" })
ok:on("action", function(ev) print("clicado") end)

ok:on("mouseenter", function(ev) print("entrou em", ev.x, ev.y) end)
ok:on("keydown", function(ev)
    if ev.key == "return" then ev:stopPropagation() end  -- impede que suba ao pai
end)
```

Um evento tem `type`, `target`, `x/y` (globais) e `lx/ly` (locais ao elemento que trata o evento).
`ev:preventDefault()` cancela a ação padrão da GUI (por exemplo, mudar o foco no `mousedown`).

### Widgets básicos

```lua
local form = gui:createWindow({ title = "Configurações", x = 60, y = 60, w = 320, h = 300 })
local c = form.content
c:setLayout("flex", { direction = "column", gap = 8, padding = 10 })

c:add(GUI.Label.new({ text = "Preferências", layoutProps = { height = "auto" } }))
c:add(GUI.Separator.new())

local sound = c:add(GUI.Checkbox.new({ text = "Som", checked = true, layoutProps = { height = "auto" } }))
sound:on("change", function(ev) print("som:", ev.value) end)

local mode = { "Fácil", "Normal", "Difícil" }
for i, name in ipairs(mode) do
    c:add(GUI.Radio.new({ text = name, group = "dificuldade", checked = (i == 2),
        layoutProps = { height = "auto" } }))
end

c:add(GUI.Toggle.new({ text = "Tela cheia", layoutProps = { height = "auto" } }))

local vol = c:add(GUI.Slider.new({ min = 0, max = 100, step = 5, value = 60, h = 20 }))
vol:on("change", function(ev) print("volume:", ev.value) end)

local prog = c:add(GUI.ProgressBar.new({ value = 0.4, layoutProps = { height = "auto" } }))

local save = c:add(GUI.Button.new({ text = "Salvar", layoutProps = { height = "auto" } }))
save:on("action", function() prog:setValue(1) end)

GUI.Tooltip.attach(save, "Grava as preferências", { delay = 0.4 })
```

Resumo dos eventos semânticos:

| Widget | Evento | Campos |
|---|---|---|
| `Button` | `action` | — |
| `Checkbox`, `Radio`, `Toggle` | `change` | `ev.value` (booleano) |
| `Slider`, `SpinBox`, `Scrollbar` | `change` | `ev.value` (número) |
| `TextInput`, `TextArea` | `change`, `submit` | `ev.text` |
| `List`, `Tree`, `Table` | `change`, `activate` | `ev.index`, `ev.indices` |
| `Dropdown` | `change` | `ev.index`, `ev.item`, `ev.value` |
| `Window` | `close`, `statechange`, `activate` | `ev.state` |

Widgets **desativados** (`setEnabled(false)`) não recebem eventos e não executam ações.
Para chamar uma ação por código: `button:activate()`.

---

## 4. Layout automático

Por padrão os filhos ficam onde você os põe (`x, y`). Para organizá-los automaticamente, escolha um
engine com `container:setLayout(...)` (ou os atalhos `flex`, `grid`, `anchors`, `absolute`).

### Flex

```lua
local box = GUI.Container.new({ w = 300, h = 200 })
box:flex({ direction = "column", gap = 6, padding = 8 })

box:add(GUI.Label.new({ text = "Cabeçalho", layoutProps = { height = "auto" } }))
box:add(GUI.Container.new({ layoutProps = { grow = 1 } }))      -- ocupa o espaço que sobra
box:add(GUI.Button.new({ text = "Rodapé", layoutProps = { height = "auto" } }))
```

Opções do engine: `direction` (`"row"`/`"column"`), `gap`, `padding`, `justify`
(`start|center|end|between|around`) e `align` (`start|center|end|stretch`).
Opções por filho em `layoutProps`: `grow`, `shrink`, `alignSelf`, `width`/`height` (número ou
`"auto"`), `minW/maxW/minH/maxH`, `margin`.

### Grid

```lua
local grid = GUI.Container.new({ w = 300, h = 120 })
grid:grid({ columns = { 80, "1fr", "2fr" }, gap = 6, padding = 6 })
grid:add(GUI.Label.new({ text = "Nome" }))
grid:add(GUI.TextInput.new({}))
grid:add(GUI.Button.new({ text = "Ir", layoutProps = { colSpan = 1 } }))
```

Trilhas: número (px), `"auto"` ou `"Nfr"`. Filhos sem `col/row` entram na primeira célula livre.

### Âncoras

```lua
local area = GUI.Container.new({ w = 300, h = 200 })
area:anchors()
area:add(GUI.Button.new({ text = "Canto", w = 80, h = 24,
    layoutProps = { anchors = { right = 8, bottom = 8 } } }))
```

Com âncoras opostas (`left` + `right`, `top` + `bottom`) o filho estica.

### Modelo de caixa

`padding`, `borderWidth` e `margin` aceitam um número ou `{ left, top, right, bottom }` e entram nos
cálculos dos engines: `el:setPadding(8)`, `el:setMargin({ left = 4 })`.

### Rolagem

```lua
local scroller = GUI.Container.new({ w = 240, h = 160, overflow = "auto" })
scroller:flex({ direction = "column", gap = 4 })
for i = 1, 50 do
    scroller:add(GUI.Label.new({ text = "Linha " .. i, layoutProps = { height = "auto" } }))
end
```

`overflow`: `visible`, `hidden`, `auto` (barra só quando necessário) ou `scroll`.
Controle por código: `scrollTo`, `scrollBy`, `scrollIntoView(el)`; evento `scroll`.

---

## 5. Janelas

```lua
local win = gui:createWindow({
    title = "Editor", x = 40, y = 40, w = 360, h = 240,
    minW = 200, minH = 120,
    resizable = true,
})
win.content:flex({ direction = "column", gap = 6, padding = 8 })
win:add(GUI.Label.new({ text = "Conteúdo", layoutProps = { height = "auto" } }))
```

- `win:add(child)` adiciona ao conteúdo da janela, que é recortado por ela.
- Clicar em qualquer ponto traz a janela para a frente.
- Estados: `win:maximize()`, `minimize()`, `restore()`; evento `statechange` (`ev.state`).
- `win:close()` destrói a janela, a menos que um listener chame `ev:preventDefault()`:

```lua
win:on("close", function(ev)
    if hasUnsavedChanges then ev:preventDefault() end
end)
```

### Janelas modais

```lua
local dlg = gui:createWindow({ title = "Confirmar", w = 260, h = 120, x = 200, y = 150, modal = true })
dlg:add(GUI.Label.new({ text = "Tem certeza?", x = 12, y = 12, w = 220, h = 20 }))
local yes = dlg:add(GUI.Button.new({ text = "Sim", x = 12, y = 60, w = 80, h = 26 }))
yes:on("action", function() dlg:close() end)
dlg:on("outsideclick", function() dlg:close() end)  -- clique no véu
```

Um véu bloqueia o mouse nas janelas de trás; o foco entra na modal e volta ao fechá-la.

---

## 6. Campos de texto

```lua
local name = GUI.TextInput.new({ placeholder = "Seu nome", maxLength = 40, h = 26 })
name:on("change", function(ev) print("texto:", ev.text) end)
name:on("submit", function(ev) print("enter:", name:getText()) end)

local pass = GUI.TextInput.new({ password = true, h = 26 })
local notes = GUI.TextArea.new({ rows = 5, wrap = true })      -- multilinha, com rolagem
local qty = GUI.SpinBox.new({ min = 0, max = 10, step = 1, value = 3, h = 26 })
qty:on("change", function(ev) print("qtd:", ev.value) end)
```

API: `getText()`, `setText(text, silent)`, `insert(text)`, `selectAll()`, `getSelectedText()`,
`setReadOnly(on)`. Cursor, seleção, Ctrl+Z/Y, Ctrl+C/X/V e UTF-8 já funcionam. Lembre-se do
`love.keyboard.setKeyRepeat(true)` no `love.load`.

---

## 7. Listas, tabelas, árvores e abas

Todos são **virtualizados**: só as linhas visíveis são desenhadas, então listas de dezenas de
milhares de itens custam o mesmo que as pequenas.

```lua
-- Lista
local list = GUI.List.new({ items = { "Maçã", "Banana", { text = "Uva", enabled = false } },
    multiple = true, w = 160, h = 120 })
list:on("change", function(ev) print("selecionados:", table.concat(ev.indices, ",")) end)
list:on("activate", function(ev) print("duplo clique em", ev.index) end)
list:addItem("Pera")

-- Tabela
local t = GUI.Table.new({
    columns = {
        { title = "Nome", key = "name", sortable = true },
        { title = "Idade", key = "age", width = 60, align = "right", sortable = true },
    },
    rows = { { name = "Ana", age = 31 }, { name = "Beto", age = 25 } },
    w = 300, h = 140,
})
t:on("sort", function(ev) print("ordenado por", ev.column.title, ev.desc) end)

-- Árvore
local tree = GUI.Tree.new({
    nodes = {
        { text = "src", expanded = true, children = { { text = "main.lua" }, { text = "gui.lua" } } },
        { text = "README.md" },
    },
    w = 200, h = 140,
})
tree:on("toggle", function(ev) print(ev.node.text, ev.expanded) end)

-- Abas
local tabs = GUI.Tabs.new({ w = 320, h = 200 })
local general = tabs:addTab("Geral")                 -- devolve o Container da aba
general:add(GUI.Label.new({ text = "Aba geral", x = 8, y = 8, w = 200, h = 20 }))
tabs:addTab("Avançado", GUI.Container.new({ transparent = true }))
```

Cada aba mantém o próprio estado (texto digitado, rolagem…) mesmo escondida.

`GUI.ListView` é a contraparte orientada a widgets: uma área rolável onde você adiciona qualquer
elemento com `view:addItem(child)`.

---

## 8. Menus, dropdowns e avisos

### Dropdown

```lua
local dd = GUI.Dropdown.new({ options = { "Pequeno", "Médio", { text = "Grande", value = 3 } },
    selected = 2, w = 140, h = 26 })
dd:on("change", function(ev) print(ev.index, ev.value) end)
```

### Menu de contexto

```lua
local function openMenu(x, y)
    GUI.Menu.show(gui, {
        { text = "Abrir", shortcut = "Ctrl+O", action = function() print("abrir") end },
        { separator = true },
        { text = "Modo", items = { { text = "Claro", checked = true }, { text = "Escuro" } } },
        { text = "Sair", enabled = false },
    }, x, y)
end

panel:on("mousedown", function(ev) if ev.button == 2 then openMenu(ev.x, ev.y) end end)
```

Enquanto aberto, o menu captura mouse e teclado; clicar fora (ou Esc) o fecha e devolve foco e
captura ao estado anterior.

### Toast

```lua
GUI.Toast.show(gui, "Salvo com sucesso", { kind = "success", duration = 2.5, position = "top-right" })
```

---

## 9. Temas e estilos

```lua
gui:setTheme("light")   -- classic | dark | light | win98 | win98css | flat | cs2d
```

### Estilo de uma instância

A precedência (maior para menor) é: `el.style[estado][prop]` → `el.style[prop]` → tema → *fallback*.

```lua
local danger = GUI.Button.new({
    text = "Apagar",
    style = {
        bg = { 0.7, 0.15, 0.15 },
        hover = { bg = { 0.85, 0.2, 0.2 } },   -- só no hover
    },
})
```

Estados: `hover`, `pressed`, `checked`, `focused`, `disabled`. Valores string `"@nome"` são tokens
do tema (`"@accent"`, `"@textDisabled"`…).

### Tema próprio

```lua
GUI.registerTheme("oceano", {
    extends = "dark",
    colors = { accent = { 0.2, 0.7, 0.9 }, window = { 0.05, 0.1, 0.15 } },
    styles = {
        button = { bg = "@accent", hover = { bg = { 0.3, 0.8, 1 } } },
    },
})
gui:setTheme("oceano")
```

Um tema derivado só troca o que quer; o resto vem do tema base. Os temas `win98`, `flat` e `cs2d`
usam sprites (9-patch) e o `win98css` é desenhado só com código (chanfros); veja `docs/themes.md`.

---

## 10. Teclado

- **Tab / Shift+Tab** percorrem os elementos `focusable` (circular, dentro da janela ativa).
  Exclua um elemento com `tabStop = false`.
- Botões ativam com **Enter/Espaço**; listas, menus e abas respondem às setas.
- O contorno de foco só aparece depois que o teclado foi usado.

### Atalhos

```lua
local id = gui.keyboard:bind("ctrl+s", function(ev) print("salvar") end)
gui.keyboard:bind("f5", reload, { repeatable = false })
gui.keyboard:bind("ctrl+enter", send, { scope = editorWindow })  -- só com foco dentro de editorWindow
gui.keyboard:unbind(id)
```

Os modificadores (`ctrl`, `shift`, `alt`, `gui`) precisam coincidir exatamente. Um callback que
retorna `false` deixa a tecla seguir adiante. Atalhos não roubam teclas de um campo de texto que as
trata (por exemplo `ctrl+c`).

---

## 11. Animações

```lua
-- tween em qualquer campo numérico ou cor do alvo
el:animate({ opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut",
    onComplete = function() el:destroy() end })

local tw = gui:animate(panel, { bg = { 1, 0, 0 } }, { duration = 1 })
tw:cancel()   -- para onde está, sem onComplete
tw:finish()   -- pula para o fim e chama onComplete
```

Easings: `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut` (ou uma função
`f(t)`). Animações de elementos destruídos são canceladas sozinhas. Atenção: um layout automático
sobrescreve `x/y/w/h` animados; anime elementos fora de containers com engine, ou `opacity` e cores.

---

## 12. Widget personalizado

Derive de `GUI.Widget` (ou `GUI.Element`) e implemente os *hooks*:

| Hook | Quando |
|---|---|
| `drawSelf(r, x, y)` | desenhar dentro de `(x, y, self.w, self.h)` (coordenadas globais) |
| `updateSelf(dt)` | todo quadro |
| `measureSelf()` | tamanho do conteúdo para `width/height = "auto"` |
| `layoutSelf()` | depois que o tamanho muda |
| `handleEvent(ev)` | eventos que chegam ao elemento |
| `onDestroy()` | limpeza |

Exemplo: um medidor clicável.

```lua
local GUI = require("love-gui")

---@class Meter : GUI.Widget
---@field new fun(props?: GUI.ElementProps): Meter
---@field value number
local Meter = GUI.Widget:extend()
Meter.styleName = "progress"           -- reaproveita as cores do tema

function Meter:create(props)
    local el = GUI.Widget.create(self, props)
    el.value = el.value or 0
    el.focusable = true
    return el
end

function Meter:setValue(v)
    v = math.max(0, math.min(1, v))
    if v == self.value then return end
    self.value = v
    self:emit("change", { value = v })  -- evento semântico: não sobe
end

function Meter:handleEvent(ev)
    if ev.type == "mousedown" and ev.button == 1 then
        self.dragging = true
        self:captureMouse()               -- continua recebendo o mouse fora dos limites
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mousemove" and self.dragging then
        self:setValue(ev.lx / self.w)
    elseif ev.type == "mouseup" and ev.button == 1 then
        self.dragging = false
        self:releaseMouse()
    end
end

function Meter:drawSelf(r, x, y)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), 3)
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fill"), 3)
    r:printIn(math.floor(self.value * 100) .. "%", x, y, self.w, self.h, "center",
        self:getStyle("fg"), r:getFont(14))
end

return Meter
```

Use como qualquer outro: `win:add(Meter.new({ w = 200, h = 22 }))`.
Regras úteis: use `r:rect/border/printIn/image` (o renderer cuida de clipping e estado gráfico);
não use `love.graphics.translate/scale/rotate` dentro de `drawSelf`; chame `self:invalidateLayout()`
(ou os setters) quando uma propriedade muda o tamanho.

---

## 13. Depuração e testes

- **Overlay de depuração:** `gui:setDebug(true)` mostra limites, o elemento sob o cursor, o recorte
  efetivo, foco, captura e FPS/memória. No demo do repositório, F12 liga e desliga.
- **Árvore em texto:** `print(GUI.Debug.dump(gui))`.
- **Suíte do repositório:** `love . --test` (use `lovec.exe` no Windows para ver a saída).
- **Benchmark:** `love . --bench [filtro]`.

---

## 14. Autocompletar no editor

A biblioteca é anotada para o Lua Language Server (extensão **Lua** do VSCode). Configure o addon do
LÖVE no `.vscode/settings.json` do seu projeto e pronto:

```json
{
    "Lua.runtime.version": "LuaJIT",
    "Lua.workspace.library": ["${3rd}/love2d/library"]
}
```

Você passa a ter props sugeridas nos construtores, tipos de retorno encadeados
(`gui:createWindow` → `GUI.Window`, `win:add(w)` → tipo de `w`) e documentação ao passar o mouse.
Detalhes em `docs/editor.md`.

---

## Próximos passos

- Explore o demo: `love .` na raiz do repositório (galeria de widgets em `examples/showcase.lua`).
- Leia `docs/architecture.md` para as decisões de projeto (eventos, foco vs. captura, coordenadas).
- Consulte `docs/widgets.md` para todas as props e eventos de cada widget.
