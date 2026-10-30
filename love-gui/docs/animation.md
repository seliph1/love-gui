# Animações

`render/animation.lua` interpola campos numéricos e cores ao longo do tempo, guiado por `dt`
(o `ctx:update(dt)` avança tudo). Uma animação nunca altera a lógica de um widget: apenas escreve
valores em campos do alvo.

```lua
el:animate({ opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut", delay = 0,
    onComplete = function(target) end })
ctx:animate(qualquerTabela, { v = 10 })   -- alvo não precisa ser Element
```

Retorna um `Tween` com `:cancel()`, `:finish()` e `:isActive()`.

| Opção | Padrão | Notas |
|---|---|---|
| `duration` | `0.25` | segundos; `0` aplica no próximo update |
| `easing` | `"quadOut"` | `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut` ou função `f(t)` |
| `delay` | `0` | segundos antes de começar |
| `onComplete` | — | roda uma vez, só em conclusão natural ou `:finish()` |

## Regras

- **Propriedades:** números e cores (`{r, g, b [, a]}`, por componente). Cores são escritas em uma
  tabela nova do alvo; tabelas compartilhadas (tema) nunca são mutadas.
- **Geometria:** em Elements, `x/y` usam `setPosition` e `w/h` usam `setSize` (invalidam o layout).
  Se um layout reposiciona o elemento, ele vence a animação no quadro seguinte; anime elementos
  fora de layout automático (ou o tamanho preferido do container).
- **Opacidade:** `el.opacity` (0..1, padrão 1) multiplica o alfa do elemento e dos descendentes
  (`Renderer.alpha`). `opacity = 0` pula o desenho da subárvore (ela continua recebendo eventos;
  use `visible`/`enabled` para isso).
- **Conflitos:** animar uma propriedade já animada no mesmo alvo substitui só aquela propriedade.
- **Cancelamento:** `:cancel()` mantém o valor atual, sem `onComplete`. Destruir o elemento (ou o
  contexto) cancela suas animações silenciosamente — não há tarefas órfãs.
- **Ordem do quadro:** entrada → `update` dos elementos → animações → layout → draw.

## Limitações

Sem sequências/paralelismo (use `onComplete`), sem animação de propriedades de estilo do tema
(anime uma cor própria do elemento) e sem transições automáticas nos widgets embutidos.
