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
| 6 | Ciclo de vida | `Context:update(dt)`: update dos elementos → layout (só se `needsLayout`) . `Context:draw()`: desenho em pré-ordem, pulando subárvores invisíveis. Entrada será adicionada antes do update (Fase 2). |
| 7 | Layout | Invalidação por flag `_layoutDirty`. Invariante: elemento sujo ⇒ pai sujo. Mudanças de tamanho/visibilidade/filhos invalidam; mudar apenas `x,y` invalida só o pai. O hook `layoutSelf()` é chamado nos elementos sujos, de cima para baixo. |
| 8 | Módulos | Caminhos relativos via `...` (a pasta pode ser renomeada, desde que o `require` inicial seja `<pasta>.gui`). Os testes usam o nome `love-gui`. |
| 9 | Testes | `love . --test` (executor próprio em `testing/`). Módulos de `core/` não dependem de `love`, exceto `Context.new` ao consultar o tamanho da janela quando `width/height` não são passados. |

## Pendentes

- Eventos: nomes, propagação, cancelamento (Fase 2).
- Foco de janela × foco de teclado × captura do mouse (Fase 2).
- Precedência de estilos e formato de tema (Fase 4).
- Gerenciamento de fontes/imagens (Fase 3).
- Limpeza de callbacks `on*` atribuídos ao destruir (Fase 2, junto com eventos).
