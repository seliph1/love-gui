# Eventos

Todos os elementos usam o mesmo mecanismo (`core/events.lua`): um objeto de evento é despachado ao
elemento-alvo e **sobe** (bubbling) até a raiz. A lista de campos de cada evento está anotada em
`GUI.Event` (`core/events.lua`) e é a referência para o autocompletar do editor (`docs/editor.md`).

## Registrar e remover listeners

```lua
local fn = button:on("click", function(ev)   -- `on` devolve o próprio listener
    print(ev.lx, ev.ly)           -- posição local ao elemento que trata o evento
    ev:stopPropagation()          -- o pai não recebe
end)
button:off("click", fn)           -- remove esse listener (devolve true se existia)
```

Ordem de entrega em cada nó do caminho alvo → raiz: primeiro `el:handleEvent(ev)` (método do widget),
depois os listeners registrados com `on`, na ordem de registro. Adicionar ou remover listeners durante
o despacho é seguro (a lista é copiada ao escrever).

## Propagação e cancelamento

| Recurso | Efeito |
|---|---|
| `ev:stopPropagation()` | impede que o evento suba para o pai (os demais listeners do mesmo nó ainda rodam) |
| `ev:preventDefault()` | cancela a ação padrão da GUI, como mudar o foco num `mousedown` |
| `bubbles = false` | o evento é entregue só ao alvo (`mouseenter`, `mouseleave`) |
| `always = true` | entrega mesmo a elementos desativados (usado para redefinir o visual em `mouseleave`/`blur`) |

Elementos desativados ou destruídos não recebem eventos.

## Eventos de entrada

Gerados por `core/input.lua` e `core/focus.lua` a partir dos callbacks do LÖVE.

| Evento | Campos principais | Observações |
|---|---|---|
| `mousedown`, `mouseup` | `x y lx ly button presses istouch` | `presses` = 2 em duplo clique |
| `click` | igual | mousedown e mouseup no mesmo elemento |
| `mousemove` | `x y lx ly dx dy` | vai à captura se houver (`el:captureMouse()`) |
| `mouseenter`, `mouseleave` | `x y` | não sobem |
| `wheel` | `dx dy` | a rolagem de `Container` com `overflow` é a ação padrão |
| `keydown`, `keyup` | `key scancode isrepeat` | vão ao elemento com foco de teclado |
| `textinput` | `text` | vai ao elemento com foco |
| `focus`, `blur` | — | não sobem |

Foco de teclado, captura do mouse e janela ativa são conceitos separados (`docs/architecture.md`).

## Eventos semânticos dos widgets

Disparados pelos próprios widgets; use-os em vez de interpretar `click`/`keydown` à mão.

| Evento | Widgets | Campos |
|---|---|---|
| `action` | Button | — |
| `change` | Checkbox, Radio, Toggle, Slider, SpinBox, Scrollbar | `value` |
| `change` | TextInput, TextArea, CodeEditor | `text` |
| `change` | List, Tree, Table, Tabs, Dropdown, Carousel | `index`; `indices` em seleção múltipla; `value`/`item` no Dropdown |
| `submit` | TextInput, ComboBox | `text` (Enter) |
| `activate` | List/Tree/Table (duplo clique ou Enter), WindowManager (janela ativada) | `index` |
| `select` | Menu, ComboBox, FileDialog, GraphEditor | `item`/`index`; `selection` no grafo |
| `open`, `close` | Menu, MenuBar | — |
| `toggle` | Tree, Accordion | `node` e `expanded`; `open` |
| `sort` | Table | `column`, `desc` |
| `scroll` | Container com `overflow` | — |
| `statechange` | Window | `state` (`normal`, `maximized`, `minimized`) |
| `close` | Window | cancelável: `ev:preventDefault()` mantém a janela aberta |
| `deactivate` | WindowManager | — |
| `outsideclick` | janela modal (backdrop) | clique fora da modal |
| `tabclose` | Tabs | — |
| `dismiss` | Toast | — |
| `command` | Console | texto digitado |
| `log` | LogView | — |
| `connect`, `disconnect`, `linkrelease`, `nodeadd`, `nodemove`, `noderemove` | GraphEditor | `link`; `port` e `output` em `linkrelease` |
| `cancel` | FileDialog | — |

A tabela é um resumo conferido contra os `emit` do código; o contrato exato de cada widget está em
`docs/widgets.md` e nas anotações `GUI.Event`.

## Atalhos de teclado

`ctx.keyboard:bind("ctrl+s", fn, { scope, repeatable })` roda **depois** do despacho de `keydown`, e só
se nenhum listener consumiu a tecla (`stopPropagation`/`preventDefault`). Detalhes em `docs/keyboard.md`.

## Boas práticas

- Remova listeners de elementos que não são seus ao destruí-los; os do próprio elemento são limpos em `destroy()`.
- Em `mousedown` que inicia arraste, chame `el:captureMouse()` e solte em `mouseup`.
- Não altere a árvore do pai dentro do listener do próprio filho sem `invalidateLayout()`.
