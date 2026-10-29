# Arquitetura e decisões

Registro das decisões do plano (seção 4). Atualize ao decidir novos itens.

## Decididas

| # | Tema | Decisão |
|---|---|---|
| 1 | Versões | LÖVE 12.0, LuaJIT (Lua 5.1 + extensões do LuaJIT). Evitar recursos exclusivos de Lua 5.3+ (ex.: operador `//`). |
| 2 | Modelo de objetos | Classes por metatabela. `Class:extend()` deriva; `Class:create(props)` constrói (copia `props` para o objeto). Herança simples; widgets compostos usam filhos. |
| 3 | Árvore | `parent`/`children`. `children[1]` = fundo, último = topo (ordem de desenho e, futuramente, hit-testing inverso). `add` rejeita (com `error`) auto-adição, ciclos e elementos destruídos; adicionar um filho que já tem pai o move. |
| 4 | Destruição | `remove()` só desanexa. `destroy()` destrói recursivamente os descendentes, chama `onDestroy`, desanexa e é idempotente. |
| 5 | Coordenadas | Pixels lógicos do LÖVE. `x, y` são locais ao pai; `getGlobalPosition()` soma os ancestrais (sem scroll por enquanto). |
| 6 | Ciclo de vida | `Context:update(dt)`: `input:update()` (valida referências e atualiza hover) → update dos elementos → layout (só se `needsLayout`). Os callbacks de entrada do LÖVE chegam entre quadros. `Context:draw()`: pré-ordem, pulando subárvores invisíveis. |
| 7 | Layout | Invalidação por flag `_layoutDirty`. Invariante: elemento sujo ⇒ pai sujo. Mudanças de tamanho/visibilidade/filhos invalidam; mudar apenas `x,y` invalida só o pai. O hook `layoutSelf()` é chamado nos elementos sujos, de cima para baixo. |
| 8 | Módulos | Caminhos relativos via `...` (a pasta pode ser renomeada, desde que o `require` inicial seja `<pasta>.gui`). Os testes usam o nome `love-gui`. |
| 9 | Testes | `love . --test` (executor próprio em `testing/`). Módulos de `core/` não dependem de `love`, exceto `Context.new` ao consultar o tamanho da janela quando `width/height` não são passados. |
| 10 | Eventos | Objeto `Event` com `target`, `currentTarget`, `x/y` globais, `lx/ly` locais ao nó atual. Só bubbling (sem fase de captura): target → raiz. `stopPropagation()` interrompe a subida (os demais listeners do mesmo nó ainda rodam); `preventDefault()` cancela a ação padrão (ex.: foco em `mousedown`). `mouseenter/mouseleave/focus/blur` não sobem. Registro: `el:on(tipo, fn)` / `el:off(tipo, fn)` (copy-on-write, seguro durante o despacho) e o hook `handleEvent(ev)` para subclasses (roda antes dos listeners). |
| 11 | Tipos de evento | `mousedown, mouseup, mousemove, click, wheel, mouseenter, mouseleave, keydown, keyup, textinput, focus, blur`. `click` = soltar sobre o mesmo elemento onde pressionou (hit-test real, ignora captura). |
| 12 | Hit-testing | Percorre do último filho ao primeiro; respeita `visible`, `hittable` e `clipChildren` (filhos fora dos limites do pai não recebem mouse). A raiz nunca é alvo de hit, mas recebe eventos que não acertaram nada. Os handlers de mouse do `Context` retornam `true` se havia elemento da GUI sob o cursor. |
| 13 | Desativado | `enabled=false` (herdado dos ancestrais): não recebe eventos nem foco, mas continua bloqueando o hit-test. `mouseleave`/`blur` são sempre entregues, para resetar o visual. |
| 14 | Três conceitos separados | Hover (`input.hovered`, por posição), captura (`el:captureMouse()`/`releaseMouse()`, explícita — não há captura implícita no press) e foco de teclado (`ctx.focus`). Teclado vai ao elemento focado, ou à raiz se não há foco. Clique foca o ancestral `focusable` mais próximo, senão limpa o foco. |
| 15 | Limpeza | `destroy` limpa hover/captura/foco (com `blur`/`mouseleave`) e descarta listeners. Remoção/ocultação/desativação são tratadas por `Input:validate()` na próxima entrada ou `update`. |
| 16 | Renderer | `render/renderer.lua` (inclui o clipping; não há `clipping.lua` separado). `Context:draw` faz `begin()` → `root:draw(r, 0, 0)` → `finish()`. `Element:draw(r, ox, oy)` calcula a posição global, guarda em `self.gx/gy` e chama `drawSelf(r, gx, gy)`. Sem renderer (`draw()` nu) tudo funciona, só sem clipping. |
| 17 | Clipping | Pilha de retângulos interseccionados via `love.graphics.setScissor` (alinhado aos eixos, coordenadas de tela). Consequência: **a GUI não usa `translate/scale/rotate`**; tudo é desenhado em coordenadas globais. `clipChildren=true` recorta os filhos aos limites do elemento (o próprio elemento não é recortado). Interseção vazia pula a subárvore; `pushClip` sempre exige `popClip`. Um scissor ativo no aplicativo vira o recorte externo. |
| 18 | Estado gráfico | `begin/finish` salvam e restauram cor, espessura de linha, fonte e scissor. Antes de cada `drawSelf`, `resetState()` põe cor branca, linha 1 e a fonte original. Primitivas aceitam `color = {r,g,b[,a]}`; `nil` mantém a cor atual. |
| 19 | Culling básico | Um elemento cujo retângulo não toca o recorte atual não chama `drawSelf` (os filhos ainda são visitados, pois podem vazar do pai). Elementos sem área nunca são descartados. |
| 20 | Texto e fontes | `render/text.lua`: cache de fontes por `(arquivo, tamanho)` em `renderer:getFont(size[, path])`, liberado em `Context:destroy`. Medição: `Text.measure`, `Text.measureWrapped`. Texto na tela: `r:print`, `r:printBox` (alinhado, com quebra) e `r:printIn` (centralizado na vertical numa caixa). Fontes são compartilhadas — nunca crie uma fonte por frame. |
| 21 | third-party | `third-party/input.lua` (InputField 3.3.1, MIT, ReFreezed) será o motor de edição do `TextInput/TextArea` (Fase 8): o widget dona do campo repassa mouse/teclado com coordenadas locais, desenha com `eachSelection/eachVisibleLine/getCursorLayout` e usa a fonte do cache (`field:setFont`). `third-party/bump.lua` (3.1.7, MIT, kikito) **não é usado pelo núcleo**; candidato a culling/consulta espacial na Fase 12 (medir antes) e a virtualização de listas na Fase 9. Ambos são cobertos por um teste de carga em `tests/test_render.lua`. |
| 22 | Temas e estilos | `render/theme.lua` (formato, registro, `extends` com fusão profunda, tokens `"@nome"` → `colors`/`metrics`) e `render/style.lua` (resolução por elemento). Temas embutidos em `themes/`: `classic` (estrutura completa) e `dark`/`light` (`extends = "classic"`, trocam só cores/métricas). `GUI.new({theme=...})` aceita nome, definição ou Theme (padrão `dark`); `ctx:setTheme` relayouta a árvore e chama `onThemeChanged`. |
| 23 | Precedência de estilo | Instância (`el.style`: estado, depois base) > tema (`el.styleName` → seus `extends` → `default`; em cada nível, estado antes do base) > `fallback` de `el:getStyle(prop, fallback)`. Estados: `disabled, pressed, checked, focused, hover`. Sem herança pela árvore de elementos. Detalhes em `docs/themes.md`. |
| 24 | 9-patch | `render/ninepatch.lua`: 9 quads, margens em px da imagem (opcional `region` de atlas), margens encolhem se o destino é pequeno, `r:ninePatch(...)`. Só estica (sem ladrilhar). Base para os temas com sprites. |
| 25 | Temas com sprites | Pacote = pasta com `theme.lua` (tema comum + `skins[nome][estado] = {image, margins, region}`); estilos apontam via propriedade `skin`; `Style.drawBackground` desenha a skin ou cai em `bg`/borda. Carregamento lazy com cache no tema. Pacotes embutidos: `win98`, `flat`. Ver `docs/themes.md`. |
| 26 | Layout | Engines em `layout/` (`absolute`, `anchors`, `flex`, `grid`, base comum e `constraints`), atribuídos com `el:setLayout(engine)`; opções do filho em `el.layoutProps`. Tamanho pedido (`setSize`) é separado do calculado (`w/h`) para evitar deriva; engines escrevem via `_setBounds` (sem invalidar ancestrais). `"auto"` mede conteúdo; min/max, o mínimo vence. Ver `docs/layouts.md`. |
| 27 | Widgets | `widgets/*.lua`, base `GUI.Widget` (Element + `Classe.new` por classe, `measureText`, `emit`). Eventos semânticos que não sobem: `action` (Button) e `change` com `ev.value` (Checkbox/Radio/Toggle/Slider). Widget desativado não recebe eventos, portanto não executa ações. Medição de texto usa o renderer do contexto (`ctx:getRenderer()`, criado sob demanda). Detalhes em `docs/widgets.md`. |
| 28 | Pressionar e arrastar | Button/Slider capturam o mouse no `mousedown` (botão 1) e liberam no `mouseup`/`blur`/ao serem desativados, para nunca deixar a captura presa. Button dispara `action` no `click` (soltar sobre o mesmo elemento). |

## Pendentes

- Ladrilhamento no 9-patch, margens de conteúdo das skins, mais skins por widget (conforme as Fases 6+) e herança de estilo pela árvore de elementos.
- Foco de janela (Fase 7), navegação Tab (Fase 11), double-click além do repasse de `presses` do LÖVE.
- Rolagem como ação padrão de `wheel` (Fase 9) e `getGlobalPosition` com offset de scroll.
- Touch/gamepad: `istouch` é repassado, sem tratamento próprio.
- Cache de medição de texto por conteúdo (Fase 12, após medir) e gerenciamento de imagens (hoje `r:image` só desenha o que o chamador carregou).
- Cantos arredondados + clipping: o scissor é retangular; filhos não são recortados pelo raio do pai.
- Alto DPI: `setScissor` usa as mesmas unidades do desenho do LÖVE (não testado em telas com escala).
