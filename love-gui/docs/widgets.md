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
| `TextInput` | `text`, `placeholder`, `readOnly`, `password`, `maxLength`, `filter` | `"change"` (`ev.text`), `"submit"` (Enter), `getText`, `setText(t, silent)`, `insert`, `selectAll`, `getSelectedText` |
| `TextArea` | Como TextInput + `rows` (4), `wrap` (true) | Enter insere quebra de linha (sem `"submit"`); rolagem vertical (roda do mouse) |

## Texto e edição (Fase 8)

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

- Slider só horizontal; sem rolagem/virtualização (Fase 9).
- Tooltip é filho da raiz: se a raiz tiver um engine de layout que reposiciona filhos, o tooltip também é afetado.
- Skins dos temas com sprites (`win98`, `flat`) só existem para `button`; os demais usam `bg`/borda do estilo.
- Foco visual: só pela cor da borda (`focused`); indicador dedicado fica para a Fase 11.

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
- Estilos: `window` (`resizeGrip`), `titlebar` (a barra ativa usa o estado `checked`) e `titlebarButton`.

Limitações: nos temas com sprites (`win98`, `flat`) a barra ativa e a inativa têm a mesma skin
(só há skin `normal` para `titlebar`); janelas modais, sempre-no-topo, barra de tarefas interna e
persistência de posição/tamanho ficam como extensões futuras; operação por teclado é da Fase 11.
