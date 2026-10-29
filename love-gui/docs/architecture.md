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

## Pendentes

- Precedência de estilos e formato de tema (Fase 4).
- Gerenciamento de fontes/imagens (Fase 3).
- Foco de janela (Fase 7), navegação Tab (Fase 11), double-click além do repasse de `presses` do LÖVE.
- Rolagem como ação padrão de `wheel` (Fase 9) e `getGlobalPosition` com offset de scroll.
- Touch/gamepad: `istouch` é repassado, sem tratamento próprio.
