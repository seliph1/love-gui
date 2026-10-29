# love-gui

Biblioteca GUI para LÖVE2D (Lua/LuaJIT). Estado: **0.0.1 — núcleo mínimo** (árvore de elementos, contexto, ciclo update/layout/draw). Veja o plano em `plano_projeto_love_gui.md` na raiz do repositório.

## Requisitos

- LÖVE 12.0 (LuaJIT). Sem dependências externas.

## Uso

Copie a pasta `love-gui/` para o seu projeto e:

```lua
local GUI = require("love-gui.gui")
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
```

Em Windows, use `lovec.exe` para ver a saída dos testes no terminal.

## Estrutura

- `gui.lua` — ponto de entrada (`GUI.new`).
- `core/` — `element.lua` (árvore), `context.lua` (raiz e ciclo de vida), `events.lua`, `input.lua`, `focus.lua`.
- `testing/` — executor e asserções; `tests/` — suítes (lista em `tests/init.lua`).
- `docs/architecture.md` — decisões arquiteturais.

## Entrada e eventos

Encaminhe os callbacks do LÖVE para `gui` (`mousemoved`, `mousepressed`, `mousereleased`, `wheelmoved`, `keypressed`, `keyreleased`, `textinput`; veja `main.lua`). Os de mouse retornam `true` se havia um elemento da GUI sob o cursor.

```lua
local b = GUI.Element.new({ x = 10, y = 10, w = 100, h = 40, focusable = true })
b:on("click", function(ev) print("clicou em", ev.lx, ev.ly) end)
b:on("keydown", function(ev) if ev.key == "return" then ev:stopPropagation() end end)
gui:add(b)
```

Eventos: `mousedown mouseup mousemove click wheel mouseenter mouseleave keydown keyup textinput focus blur`. Propriedades de elemento: `enabled`, `focusable`, `hittable`, `clipChildren`. Captura do mouse: `el:captureMouse()` / `el:releaseMouse()`. Detalhes em `docs/architecture.md`.
