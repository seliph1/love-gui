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
