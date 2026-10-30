# Desempenho

## Benchmark

```
love . --bench              # todos os cenários
love . --bench grid         # só os cenários cujo nome contém "grid"
```

(Em Windows, use `lovec.exe` para ver a saída no terminal.) O código está em
`testing/benchmark.lua`; para um cenário novo, adicione uma função em `scenes` e uma entrada em
`Bench.scenes`.

Para cada cenário são medidos, como médias por chamada, o tempo (ms) e a memória alocada (KB,
com o GC parado durante a medição):

| Coluna | O que mede |
|---|---|
| setup | montar a árvore + primeiro `update` (inclui o primeiro layout) |
| layout | relayout **completo** (todos os elementos marcados como sujos) |
| ocioso | `ctx:layout()` sem nada sujo (deve ser ~0) |
| update | `ctx:update(dt)` de um quadro sem mudanças |
| hit | `ctx:hitTest(x, y)` no centro da tela |
| draw | `ctx:draw()` num Canvas, com o `love.graphics` real |

Os números dependem da máquina, do driver e do tema: compare sempre antes/depois **na mesma
máquina**. `draw` inclui o custo das chamadas gráficas do LÖVE, que domina o resultado.

### Cenários

`flat_widgets` (centenas a milhares de widgets em Flex, com clipping), `deep_nesting` (40 níveis
de Flex aninhados), `grid` (500 a 8000 células), `big_list` (100 mil itens) e `big_table`
(50 mil linhas) — estes dois virtualizados —, e `windows` (10 janelas sobrepostas).

### Resultados de referência (Fase 12)

LuaJIT 2.1, LÖVE 12 (nightly), tema `dark`, janela 960×600:

| Cenário | Elementos | layout | update | hit | draw |
|---|---:|---:|---:|---:|---:|
| flat_widgets (150 linhas) | 602 | 0,32 ms | 0,03 ms | 0,001 ms | 6,2 ms |
| flat_widgets (1000 linhas) | 4002 | 2,2 ms | 0,22 ms | 0,006 ms | 4,4 ms |
| deep_nesting (40) | 83 | 0,07 ms | 0,005 ms | 0,001 ms | 1,0 ms |
| grid (2000) | 2002 | 1,1 ms | 0,12 ms | 0,03 ms | 8,1 ms |
| grid (8000) | 8002 | 5,1 ms | 0,47 ms | 0,09 ms | 8,3 ms |
| big_list (100 mil) | 3 | 0,02 ms | 0,001 ms | 0,0001 ms | 0,20 ms |
| big_table (50 mil) | 3 | 0,02 ms | 0,001 ms | 0,0001 ms | 0,50 ms |
| windows (10) | 202 | 0,09 ms | 0,007 ms | 0,0003 ms | 1,3 ms |

Conclusões das medições:

- `ocioso` é ~0: sem invalidação, o layout não custa nada.
- Listas e tabelas virtualizadas custam o mesmo com 100 itens ou 100 mil (só as linhas
  visíveis são desenhadas).
- `draw` fica quase constante entre 1000 e 4000 widgets porque o clipping descarta o que está
  fora da área visível (`Renderer:isVisible`); o custo acompanha o número de elementos
  **visíveis**.
- O relayout completo aloca ~0,5 KB por elemento (tabelas auxiliares dos engines). É raro
  (só quando algo é invalidado) e não foi otimizado.

## Container rolável com muitos filhos (índice espacial)

Cenário `scroll_panel`: `Container` com `overflow = "auto"`, N botões posicionados livremente,
rolado para o meio. Modelo: o ts2d (`scrollpanel` do loveframes) indexa os filhos num hash
espacial; aqui o índice é próprio (`core/spatial.lua`), reconstruído a cada layout e consultado
com a área visível. Medido na mesma máquina (`love . --bench scroll_panel`), sem índice → com
índice (células de 128 px):

| Filhos | hit-test | draw | layout completo | update |
|---|---|---|---|---|
| 5 000 | 0,064 → 0,005 ms | 3,85 → 4,03 ms | 0,27 → 0,82 ms | 0,46 → 0,75 ms |
| 20 000 | 0,270 → 0,005 ms | 5,03 → 3,88 ms | 1,37 → 5,29 ms | 1,98 → 3,67 ms |
| 50 000 | 1,02 → 0,005 ms | 7,98 → 3,88 ms | 5,30 → 16,4 ms | 5,59 → 8,32 ms |

Hit-test e desenho passam a custar o mesmo com qualquer quantidade de filhos (o resto do draw é
o custo dos ~280 botões visíveis). O preço é o relayout: reconstruir o índice custa ~0,3 µs por
filho e só acontece quando o layout muda (redimensionar, adicionar, mover), nunca ao rolar. O
`update` continua visitando todos os filhos (o ruído de uma execução para outra é grande).
O índice só é criado com ao menos `Container.indexThreshold` (64) filhos e `overflow` ativo.
Para milhares de itens *uniformes*, `List`/`Tree`/`Table` (virtualização por dados) continuam
mais baratos, pois não criam um elemento por item.

## Otimizações feitas (com medição)

| Problema medido | Correção | Antes → depois |
|---|---|---|
| Layout do Grid com custo **quadrático**: cada item sem posição fixa reexaminava a grade desde a linha 1, e o deslocamento de cada trilha era somado desde a primeira | `place` guarda células ocupadas por linha e a primeira linha com vaga; os deslocamentos das trilhas são acumulados uma vez | 2000 células: 28,7 → 1,1 ms; 8000 células: 453 → 5,1 ms |
| `Style.resolve` alocava uma tabela de estados a cada propriedade lida (6 a 8 vezes por botão por quadro) | tabela de estados reaproveitada nos caminhos internos (`Style.states` público continua devolvendo uma tabela nova) | alocação por quadro no `draw` (150 linhas): 470 KB → 0,5 KB; `draw` ~15% mais rápido |

O Grid ganhou testes de regressão (`testing/test_layout.lua`): preenchimento de buracos por itens
sem posição e ordem de leitura em 1000 células.

## Boas práticas para quem usa a biblioteca

- Prefira `List`/`Table`/`Tree` (virtualizados) a milhares de widgets numa `ListView`.
- Use `clipChildren = true` em áreas rolláveis: o desenho e o hit-test descartam o que está fora.
- Evite mudar `x/y/w/h` (ou chamar `setText` etc.) a cada quadro sem necessidade: cada mudança
  invalida o layout do pai e dos ancestrais. Mudanças com o mesmo valor são ignoradas.
- Fontes são compartilhadas por tamanho/arquivo no cache do renderer; não crie fontes por widget.

## Limitações e pendências conhecidas

- `Style.resolve` ainda percorre a cadeia do tema por propriedade; não há cache de estilo
  resolvido por elemento (não houve gargalo medido).
- A medição de texto (`Label:measureSelf`) não é guardada em cache; só é refeita em relayout.
- O `draw` percorre a árvore inteira; subárvores fora da tela são evitadas apenas via
  `clipChildren`.
- Não há benchmark de `TextArea` com texto muito longo nem de `Tree` com muitos nós.

## Campos de texto longos

`love . --bench text` mede `TextInput`/`TextArea` com 13 mil e 200 mil caracteres (cursor no fim, foco ativo).
Correções guiadas pela medição: (1) `TextInput` imprime só o trecho visível de linhas longas (`visibleSlice`);
(2) `InputField` memoiza `utf8.len` e `font:getWidth` por conteúdo (esvaziados em `updateWrap`);
(3) `_sync` parte do estado das barras de rolagem do quadro anterior — antes, recomeçar sem barras mudava a
largura duas vezes por quadro e refazia a quebra de linhas do texto inteiro. Desenho por quadro:
TextInput 13 mil chars 7,2→0,15 ms; 200 mil 108→0,24 ms; TextArea 13 mil 5,3→0,3 ms.
Limitação: selecionar uma linha muito longa inteira ainda mede o texto selecionado a cada quadro (~2 ms com 13 mil chars).
