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
| `Container` | `clipChildren` (padrão `true`), `transparent` | `setLayout`, `add` |
| `Label` | `text`, `align`, `wrap` | `setText`. Transparente ao mouse |
| `Separator` | `vertical`, `thickness` (1) | Transparente ao mouse |
| `Button` | `text`, `align` | `"action"`, `setText`, `activate()` |
| `Checkbox` | `text`, `checked` | `"change"`, `setChecked(v, silent)`, `toggle()` |
| `Radio` | `text`, `checked`, `group` | Como Checkbox; marcar desmarca os irmãos do mesmo `group`; clicar no marcado não desmarca |
| `Toggle` | `text`, `checked` | Como Checkbox (interruptor) |
| `Image` | `image`, `fit` (`stretch`/`contain`/`none`), `tint` | `setImage`. Tamanho padrão = o da imagem |
| `ProgressBar` | `value`, `min` (0), `max` (1) | `setValue`, `getFraction()`. Não interativa |
| `Slider` | `value`, `min` (0), `max` (1), `step` | `"change"`, `setValue(v, silent)`. Arraste com captura do mouse |
| `Tooltip` | `text`, `delay` (0.5 s) | `Tooltip.attach(alvo, texto, { delay })` |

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

- Slider só horizontal; sem rolagem/virtualização (Fase 9).
- Tooltip é filho da raiz: se a raiz tiver um engine de layout que reposiciona filhos, o tooltip também é afetado.
- Skins dos temas com sprites (`win98`, `flat`) só existem para `button`; os demais usam `bg`/borda do estilo.
- Foco visual: só pela cor da borda (`focused`); indicador dedicado fica para a Fase 11.
