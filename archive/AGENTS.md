<!-- ARCHIVED 2026-10-31: the original project plan and progress log, kept as a historical record in its
original language (Portuguese). It is no longer maintained and no longer acts as the agent instructions file.
The current documentation is in love-gui/docs/ (index: love-gui/docs/README.md). -->

# Plano de Projeto — Biblioteca GUI Reutilizável para LÖVE2D

> **Status (2026-10-31): projeto concluído na versão `0.0.1`.** Todas as fases (0 a 14), o MVP e os itens do checklist (§13) foram entregues e verificados; o balanço final, as divergências em relação ao plano e o que ficou como backlog estão no [§16](#16-encerramento-do-projeto). Este documento está **fechado**: trabalho novo deve abrir um novo plano, sem reabrir as fases abaixo.

> **Objetivo deste documento:** orientar um agente de programação a implementar uma biblioteca GUI modular, reutilizável e extensível para aplicações feitas com LÖVE2D e Lua. Este arquivo é a especificação inicial do projeto e deve ser mantido atualizado conforme decisões técnicas forem tomadas.

## 1. Instruções para o agente

Você está construindo uma biblioteca GUI de uso geral para LÖVE2D, com aparência e comportamento inspirados em toolkits de interface desktop.

### Regras de trabalho

1. **Inspecione o repositório antes de alterar arquivos.** Identifique a versão do LÖVE, a versão de Lua, a estrutura existente, convenções, testes e dependências.
2. **Implemente em etapas pequenas e funcionais.** Não crie todos os módulos vazios de uma vez nem tente implementar a biblioteca inteira em um único passo.
3. **Consulte este documento antes de cada tarefa** e mantenha-o atualizado se decisões ou prioridades mudarem.
4. **Não presuma que funcionalidades estão concluídas.** Verifique o código, execute os testes disponíveis e valide o comportamento real.
5. **Não introduza dependências externas sem necessidade.** Prefira as APIs nativas do LÖVE e Lua quando forem adequadas.
6. **Preserve a compatibilidade definida pelo projeto.** Se a versão mínima de LÖVE/Lua não estiver definida, investigue o estado do repositório e proponha uma decisão antes de usar recursos incompatíveis.
7. **Priorize uma API pública consistente.** Não invente convenções diferentes para cada widget.
8. **Evite abstrações prematuras.** Implemente a menor arquitetura que satisfaça os requisitos atuais, deixando extensões possíveis sem superengenharia.
9. **Leve desempenho em consideração desde o início**, mas otimize com base em medições e evite complexidade sem benefício demonstrado.
10. **Teste cada etapa.** Ao concluir uma tarefa, execute os testes e exemplos pertinentes; relate o que foi implementado, o que foi testado e o que permanece pendente.
11. **Não sobrescreva trabalho existente sem necessidade.** Antes de refatorar ou substituir arquivos, entenda seu papel e preserve mudanças úteis.
12. **Atualize a documentação e os exemplos junto com a API.**
13. Se houver uma decisão arquitetural importante em aberto, registre as opções, escolha a alternativa mais simples e coerente com os requisitos, e documente a decisão.
14. Não declare a biblioteca pronta enquanto os critérios de aceitação da etapa correspondente não forem atendidos.
15. **Não faça commits automaticamente.** Deixe as alterações no working tree e só crie commits quando o usuário pedir explicitamente.

### Processo recomendado para cada tarefa

1. Ler esta especificação e inspecionar os módulos envolvidos.
2. Identificar dependências e definir um escopo pequeno.
3. Descrever brevemente o plano de implementação.
4. Implementar o código e os testes.
5. Executar testes e exemplos; corrigir regressões.
6. Atualizar documentação, checklist e changelog, quando aplicável.
7. Resumir arquivos alterados, decisões tomadas, resultados dos testes e próximos passos.

---

## 2. Visão geral

Construir uma biblioteca GUI que permita desenvolver interfaces complexas em LÖVE2D sem implementar manualmente a renderização, o posicionamento e a interação de cada componente.

A biblioteca deverá oferecer:

- Árvore de elementos e containers.
- Janelas independentes, arrastáveis e redimensionáveis.
- Widgets reutilizáveis.
- Sistema unificado de entrada, eventos, foco e captura do mouse.
- Layout absoluto, Flexbox inspirado em CSS, Grid e âncoras.
- Temas e estilos personalizáveis.
- Renderização, clipping e tratamento de texto.
- Campos de texto, menus, listas, tabelas, árvores e abas.
- Rolagem e suporte a conteúdo extenso.
- Navegação por teclado.
- Animações básicas.
- Ferramentas de depuração, testes, exemplos e documentação.

### Princípios arquiteturais

- **Modularidade:** cada subsistema tem responsabilidades definidas.
- **Reutilização:** widgets não dependem de uma aplicação específica.
- **Extensibilidade:** é possível criar componentes, layouts e temas personalizados.
- **Consistência:** todos os componentes usam as mesmas regras de entrada, eventos e estilos.
- **Desempenho:** evitar trabalho e alocações desnecessários em caminhos executados frequentemente.
- **Separação de responsabilidades:** comportamento, layout, estilo e desenho não devem ficar acoplados desnecessariamente.
- **API pública estável:** convenções devem ser documentadas e aplicadas uniformemente.

---

## 3. Arquitetura de arquivos proposta

A estrutura abaixo é o destino arquitetural, não uma exigência para criar todos os arquivos imediatamente. Adicione cada módulo quando ele se tornar necessário.

```text
love-gui/
├── gui.lua
├── README.md
├── LICENSE
├── CHANGELOG.md
├── core/
│   ├── context.lua
│   ├── element.lua
│   ├── events.lua
│   ├── input.lua
│   ├── focus.lua
│   ├── state.lua
│   ├── scheduler.lua
│   └── utils.lua
├── window/
│   ├── manager.lua
│   ├── window.lua
│   ├── titlebar.lua
│   └── controls.lua
├── layout/
│   ├── base.lua
│   ├── absolute.lua
│   ├── flex.lua
│   ├── grid.lua
│   ├── anchors.lua
│   └── constraints.lua
├── widgets/
│   ├── container.lua
│   ├── label.lua
│   ├── button.lua
│   ├── checkbox.lua
│   ├── radio.lua
│   ├── toggle.lua
│   ├── text_input.lua
│   ├── text_area.lua
│   ├── slider.lua
│   ├── progress_bar.lua
│   ├── dropdown.lua
│   ├── list.lua
│   ├── list_view.lua
│   ├── tree.lua
│   ├── table.lua
│   ├── tabs.lua
│   ├── scrollbar.lua
│   ├── menu.lua
│   ├── tooltip.lua
│   ├── separator.lua
│   ├── image.lua
│   └── canvas.lua
├── render/
│   ├── renderer.lua
│   ├── theme.lua
│   ├── style.lua
│   ├── clipping.lua
│   ├── text.lua
│   └── animation.lua
├── themes/
│   ├── classic.lua
│   ├── dark.lua
│   └── light.lua
├── accessibility/
│   ├── keyboard.lua
│   └── navigation.lua
├── testing/
│   ├── test_runner.lua
│   └── assertions.lua
├── examples/
│   ├── main.lua
│   ├── desktop.lua
│   ├── widgets.lua
│   ├── layout.lua
│   ├── text_editor.lua
│   ├── menus.lua
│   └── custom_widget.lua
└── docs/
    ├── getting_started.md
    ├── architecture.md
    ├── widgets.md
    ├── layouts.md
    ├── events.md
    ├── themes.md
    └── performance.md
```

### Responsabilidades

| Subsistema | Responsabilidade |
|---|---|
| `gui.lua` | API pública e ponto de entrada |
| `core/` | Elementos, contexto, eventos, entrada, foco e estado |
| `window/` | Janelas, ordem visual, arraste e redimensionamento |
| `layout/` | Cálculo de posições e dimensões |
| `widgets/` | Componentes visuais e interativos |
| `render/` | Desenho, clipping, texto, estilos e animações |
| `themes/` | Temas predefinidos |
| `accessibility/` | Navegação e acessibilidade de teclado |
| `testing/` | Infraestrutura e utilitários de teste |
| `examples/` | Aplicações demonstrativas e testes manuais |
| `docs/` | Documentação técnica e de uso |

---

## 4. Decisões arquiteturais que precisam ser definidas

Antes de implementar muitos widgets, registre as decisões abaixo em `docs/architecture.md` ou em pequenos documentos de decisão arquitetural.

1. **Versões suportadas:** versão mínima do LÖVE e versão de Lua.
2. **Modelo de objetos:** convenção de construtores, herança/composição e destruição.
3. **Árvore de elementos:** regras de parent/child, ordem, remoção e prevenção de ciclos.
4. **Coordenadas:** pixels lógicos do LÖVE; diferença entre coordenadas locais e globais.
5. **Ciclo de vida:** ordem de entrada, atualização, layout, animação e desenho.
6. **Eventos:** nomes, callbacks, propagação, cancelamento e ações padrão.
7. **Foco:** distinguir foco de janela, foco de teclado e captura do mouse.
8. **Layout:** regras para dimensões fixas, automáticas, mínimas/máximas e espaço disponível.
9. **Estilos:** precedência de propriedades explícitas, estilos de componente, herança e tema.
10. **Recursos:** compartilhamento e liberação de fontes, imagens e outros recursos.
11. **API pública:** nomes consistentes para criação, configuração, eventos e remoção.
12. **Testes:** como executar testes automatizados e exemplos de integração.

Não bloqueie todo o trabalho por causa de decisões secundárias. Para cada decisão, escolha a opção simples que atenda aos requisitos atuais e documente a justificativa.

---

## 5. Modelo de elementos e ciclo de vida

A interface será representada por uma árvore de elementos. Cada elemento poderá ter um pai e filhos, além de posição, dimensões, visibilidade, estado, estilo, configuração de layout e métodos de atualização/desenho.

Exemplo conceitual:

```text
GUI
└── WindowManager
    ├── Window: Editor
    │   └── Container
    │       ├── Label
    │       ├── TextInput
    │       └── Button
    └── Window: Properties
        └── Container
            ├── Label
            └── Slider
```

### Requisitos da árvore

- Adicionar e remover filhos com segurança.
- Impedir que um elemento seja adicionado a si mesmo ou a um descendente.
- Definir a ordem dos filhos para desenho e hit-testing.
- Remover callbacks e referências internas ao destruir um elemento.
- Propagar invalidação de layout quando propriedades relevantes mudarem.
- Respeitar visibilidade e clipping.
- Evitar referências circulares involuntárias.
- Documentar se a remoção de um elemento também destrói seus descendentes.

### Coordenadas e geometria

- Coordenadas de elementos são locais ao pai, salvo documentação explícita em contrário.
- O sistema deve poder obter as coordenadas globais necessárias para hit-testing e desenho.
- Separar a área externa do elemento, sua área de conteúdo e a área de clipping.
- Definir o comportamento de elementos que ultrapassam os limites do pai.

### Ciclo de vida sugerido

1. Receber e despachar eventos de entrada.
2. Atualizar estado dos componentes.
3. Recalcular layouts invalidados.
4. Atualizar animações e tarefas agendadas.
5. Desenhar elementos visíveis.

A ordem definitiva deve ser testada e documentada. Operações caras não precisam ocorrer em todos os quadros se nada relevante mudou.

---

## 6. Fases de implementação

Implemente as fases na ordem indicada, ajustando dependências conforme o código real. Cada fase tem entregáveis e critérios de conclusão; não avance deixando regressões conhecidas sem registrar.

### Fase 0 — Requisitos e preparação

**Tarefas**
- Inspecionar o repositório e o ambiente.
- Definir versão mínima de LÖVE/Lua.
- Definir convenções de módulos, API e nomenclatura.
- Documentar árvore de elementos, coordenadas e ciclo de vida.
- Preparar um exemplo mínimo que rode no LÖVE.
- Definir como os testes serão executados.

**Entregáveis**
- `README.md` inicial.
- `docs/architecture.md`.
- Exemplo mínimo executável.
- Lista de decisões e pendências.

**Aceitação**
- O projeto pode ser iniciado localmente.
- As decisões essenciais estão documentadas.
- O agente consegue explicar como executar o exemplo e os testes.

### Fase 1 — Núcleo

**Arquivos principais**
- `gui.lua`
- `core/context.lua`
- `core/element.lua`
- `core/state.lua`
- `core/utils.lua`

**Tarefas**
- Implementar criação de uma instância da GUI.
- Implementar árvore de elementos.
- Implementar operações de adicionar/remover filhos.
- Implementar posição, tamanho e visibilidade.
- Implementar ciclo de atualização/desenho básico.
- Implementar invalidação de layout.
- Estabelecer convenções de destruição.

**Aceitação**
- É possível criar uma árvore de elementos, atualizá-la e desenhá-la.
- Adicionar/remover elementos não deixa referências inválidas.
- Tentativas de criar ciclos são rejeitadas.
- Existe um exemplo automatizado ou manual reproduzível.

### Fase 2 — Entrada, eventos e foco

**Arquivos principais**
- `core/input.lua`
- `core/events.lua`
- `core/focus.lua`

**Tarefas**
- Encaminhar callbacks do LÖVE para a GUI.
- Implementar hit-testing respeitando ordem visual, visibilidade e clipping.
- Implementar hover, pressionamento, liberação e clique.
- Implementar propagação e cancelamento de eventos.
- Implementar captura do mouse para operações contínuas.
- Implementar foco de teclado e transferência de foco.
- Tratar eventos de rolagem e entrada de texto.

**Aceitação**
- Um botão experimental recebe hover e cliques corretamente.
- Elementos cobertos por outros elementos não recebem cliques indevidos.
- Arraste/captura continua funcionando fora dos limites do elemento.
- O foco não permanece em elementos removidos ou desativados.

### Fase 3 — Renderização e clipping

**Arquivos principais**
- `render/renderer.lua`
- `render/clipping.lua`
- `render/text.lua`

**Tarefas**
- Centralizar operações comuns de desenho.
- Implementar retângulos, bordas, texto e imagens.
- Implementar clipping aninhado.
- Preservar/restaurar o estado gráfico necessário.
- Implementar alinhamento e medição de texto.
- Definir gerenciamento e reutilização de fontes e imagens.

**Aceitação**
- A árvore pode ser desenhada com texto e formas.
- Filhos não desenham fora de regiões com clipping.
- O estado gráfico do LÖVE não vaza de um componente para outro.

### Fase 4 — Temas e estilos

**Arquivos principais**
- `render/theme.lua`
- `render/style.lua`
- `themes/classic.lua`
- `themes/dark.lua`
- `themes/light.lua`

**Tarefas**
- Definir formato dos temas.
- Definir precedência das propriedades.
- Definir dimensões e cores padrão.
- Implementar troca de tema.
- Garantir que estilos específicos substituam valores padrão corretamente.

**Aceitação**
- A mesma interface pode mudar de tema sem modificar o código dos widgets.
- Propriedades explícitas são resolvidas de acordo com a precedência documentada.

### Fase 5 — Layouts

**Arquivos principais**
- `layout/base.lua`
- `layout/absolute.lua`
- `layout/flex.lua`
- `layout/grid.lua`
- `layout/anchors.lua`
- `layout/constraints.lua`

**Implementar nesta ordem**
1. Absoluto.
2. Flex básico.
3. Dimensões automáticas e limites.
4. Grid.
5. Âncoras.
6. Restrições adicionais, se necessárias.

**Tarefas**
- Definir interface comum para mecanismos de layout.
- Implementar cálculo e aplicação de posições/dimensões.
- Implementar margens internas, espaçamento e alinhamento.
- Implementar dimensões fixas, automáticas, mínimas e máximas.
- Invalidar layout quando o conteúdo ou o tamanho mudar.
- Evitar recálculos desnecessários.

**Aceitação**
- Um container Flex com cabeçalho, conteúdo e rodapé reorganiza-se ao redimensionar.
- Grid organiza elementos em linhas e colunas.
- Layouts aninhados e clipping funcionam em conjunto.
- Há testes para dimensões-limite e containers vazios.

### Fase 6 — Containers e widgets básicos

**Widgets**
- `Container`
- `Label`
- `Separator`
- `Button`
- `Checkbox`
- `Radio`
- `Toggle`
- `Image`
- `ProgressBar`
- `Slider`
- `Tooltip`

**Tarefas**
- Implementar cada widget utilizando o núcleo comum.
- Padronizar estados normal, hover, pressionado, focado e desativado quando aplicável.
- Definir eventos e propriedades públicas.
- Definir dimensões preferidas ou automáticas quando apropriado.
- Atualizar exemplos e documentação.

**Aceitação**
- É possível construir um formulário de configurações sem desenhar os widgets manualmente.
- Os componentes seguem as mesmas convenções de estilo e eventos.
- Widgets desativados não executam ações.

### Fase 7 — Janelas

**Arquivos principais**
- `window/manager.lua`
- `window/window.lua`
- `window/titlebar.lua`
- `window/controls.lua`

**Tarefas**
- Criar e destruir janelas.
- Manter ordem visual e janela ativa.
- Implementar barra de título e arraste.
- Implementar redimensionamento pelas bordas e cantos.
- Respeitar tamanhos mínimos/máximos.
- Implementar botões de fechar, minimizar e maximizar conforme o escopo.
- Separar foco da janela, foco do teclado e captura do mouse.
- Integrar conteúdo da janela ao sistema de clipping e layout.

**Extensões posteriores**
- Janelas modais.
- Diálogos de confirmação.
- Janelas sempre no topo.
- Minimização em barra de tarefas interna.
- Persistência de posição e dimensões.

**Aceitação**
- Várias janelas podem coexistir e se sobrepor.
- Clique em uma janela a traz para a frente de forma consistente.
- Arraste e redimensionamento funcionam sem saltos.
- Interações com o conteúdo respeitam a janela ativa e o clipping.

### Fase 8 — Texto e edição

**Arquivos principais**
- `widgets/text_input.lua`
- `widgets/text_area.lua`

**Tarefas**
- Implementar entrada de texto com `love.textinput` e APIs adequadas do LÖVE.
- Implementar cursor, seleção, navegação, Backspace e Delete.
- Integrar copiar, cortar e colar ao clipboard.
- Implementar placeholder, somente leitura e limites configuráveis.
- Implementar rolagem horizontal para campo de linha única.
- Implementar quebra de linha e rolagem vertical na área multilinha.
- Tratar texto Unicode sem confundir bytes com caracteres.
- Testar entrada por composição/IME quando suportada pelo ambiente.

**Aceitação**
- Campo de texto permite editar, selecionar e navegar pelo conteúdo.
- Copiar/colar funciona nos ambientes suportados.
- Texto longo permanece navegável e desenhado dentro do clipping.
- A documentação descreve limitações conhecidas de Unicode/IME.

### Fase 9 — Widgets avançados

**Widgets**
- `Dropdown`
- `List`
- `ListView`
- `Tree`
- `Table`
- `Tabs`
- `Scrollbar`
- `Menu`

**Tarefas**
- Implementar seleção única/múltipla quando apropriado.
- Implementar rolagem e clipping.
- Implementar menus suspensos, submenus e menus de contexto.
- Implementar cabeçalhos, colunas e seleção em tabelas.
- Implementar expansão/recolhimento em árvores.
- Implementar abas e conteúdo independente.
- Avaliar virtualização para listas e tabelas grandes.

**Aceitação**
- Componentes funcionam dentro de janelas e containers.
- Menus fecham ao clicar fora e não deixam captura/foco presos.
- Conteúdo extenso pode ser percorrido sem desenhar todos os itens desnecessariamente, quando houver virtualização.

### Fase 10 — Animações

**Arquivo principal**
- `render/animation.lua`

**Tarefas**
- Implementar interpolação baseada em `dt`.
- Oferecer transições simples de cor, opacidade e posição.
- Permitir cancelar ou concluir animações com segurança.
- Evitar que animações alterem diretamente a lógica de cada widget.

**Aceitação**
- Transições básicas são previsíveis e não criam tarefas órfãs após destruir elementos.

### Fase 11 — Acessibilidade e teclado

**Arquivos principais**
- `accessibility/keyboard.lua`
- `accessibility/navigation.lua`

**Tarefas**
- Implementar Tab/Shift+Tab.
- Ativar botões por teclado.
- Navegar por menus, listas e abas.
- Exibir foco visual consistente.
- Permitir atalhos configuráveis.
- Documentar o que depende de integração externa ao LÖVE.

**Aceitação**
- A demonstração principal pode ser operada por teclado nas ações principais.
- A ordem de navegação é previsível.
- Elementos desativados são ignorados na navegação.

### Fase 12 — Desempenho e escalabilidade

**Tarefas**
- Criar benchmark reproduzível.
- Medir tempo de layout, atualização, hit-testing e desenho.
- Evitar alocações temporárias desnecessárias em caminhos quentes.
- Reutilizar estruturas internas quando isso simplificar sem comprometer a segurança.
- Evitar medir texto repetidamente quando o conteúdo não mudou.
- Desenhar apenas elementos relevantes/visíveis quando possível.
- Implementar ou aperfeiçoar virtualização de listas grandes.
- Otimizar apenas após identificar gargalos.

**Aceitação**
- Benchmarks e instruções para executá-los estão documentados.
- Não há regressão grave de desempenho conhecida sem registro.
- Otimizações têm justificativa mensurável.

### Fase 13 — Testes e depuração

**Tarefas**
- Criar testes unitários para árvore, geometria, eventos, foco e layouts.
- Criar testes de integração para janelas e widgets combinados.
- Criar modo de depuração com limites dos elementos, coordenadas, clipping, foco e elemento sob o cursor.
- Usar exemplos como testes manuais de regressão.
- Documentar como executar a suíte.

**Aceitação**
- Testes podem ser executados por um procedimento documentado.
- Falhas críticas nos subsistemas centrais são cobertas por testes.
- O modo de depuração ajuda a localizar problemas de layout e interação.

### Fase 14 — Documentação e distribuição

**Tarefas**
- Documentar instalação e inicialização.
- Documentar API pública, widgets, eventos, layouts e temas.
- Documentar criação de widgets personalizados.
- Criar exemplos completos.
- Manter `CHANGELOG.md`.
- Definir versionamento.
- Testar a biblioteca em uma aplicação separada do repositório.
- Verificar caminhos, carregamento de recursos e empacotamento.

**Aceitação**
- Uma pessoa que não conhece o código consegue executar o exemplo inicial seguindo o README.
- A API pública principal está documentada.
- A biblioteca pode ser copiada/incluída em outro projeto LÖVE.

---

## 7. API pública inicial pretendida

A API abaixo é apenas uma proposta inicial. Antes de implementar muitos componentes, confirme sua consistência e documente a versão escolhida.

Exemplo de integração:

```lua
local GUI = require("love-gui.gui")
local gui = GUI.new({ theme = "dark" })

function love.update(dt)
    gui:update(dt)
end

function love.draw()
    gui:draw()
end

function love.mousepressed(x, y, button, istouch, presses)
    gui:mousepressed(x, y, button, istouch, presses)
end

function love.mousereleased(x, y, button, istouch, presses)
    gui:mousereleased(x, y, button, istouch, presses)
end

function love.mousemoved(x, y, dx, dy, istouch)
    gui:mousemoved(x, y, dx, dy, istouch)
end

function love.wheelmoved(x, y)
    gui:wheelmoved(x, y)
end

function love.keypressed(key, scancode, isrepeat)
    gui:keypressed(key, scancode, isrepeat)
end

function love.textinput(text)
    gui:textinput(text)
end
```

A biblioteca poderá oferecer construtores como `gui:createWindow(...)`, `container:add(...)` ou uma API equivalente. Escolha uma convenção única e aplique-a em todos os widgets.

O exemplo de integração deve ser atualizado se a API real diferir da proposta.

---

## 8. MVP — primeira versão utilizável

O MVP deve ser concluído antes de tentar implementar todos os widgets avançados.

### Escopo obrigatório

- [x] Contexto e árvore de elementos.
- [x] Adição, remoção e destruição segura de elementos.
- [x] Entrada e eventos básicos.
- [x] Hit-testing e foco de teclado.
- [x] Captura do mouse.
- [x] Renderização e clipping.
- [x] Tema escuro inicial.
- [x] Layout absoluto.
- [x] Flex básico.
- [x] Container e Label.
- [x] Button e Checkbox.
- [x] Campo de texto básico.
- [x] Gerenciador de janelas.
- [x] Arraste e redimensionamento.
- [x] Exemplo com múltiplas janelas.
- [x] README e documentação mínima.
- [x] Testes para funcionalidades críticas.

### Demonstração de aceitação do MVP

Criar uma aplicação demonstrativa contendo uma janela arrastável e redimensionável com título, label, campo de texto e botão. Deve ser possível digitar, clicar, mover a janela, redimensioná-la, alternar o foco e verificar o clipping do conteúdo.

Não considerar o MVP concluído até que a demonstração funcione e os testes correspondentes tenham sido executados.

---

## 9. Marcos de entrega

### Marco 1 — Núcleo funcional
Árvore de elementos, contexto, atualização e desenho básico.

### Marco 2 — Primeira interface interativa
Containers, labels, botões, eventos, foco e tema básico.

### Marco 3 — Primeira janela desktop
Múltiplas janelas, foco, ordem visual, arraste, redimensionamento e clipping.

### Marco 4 — Layouts automáticos
Flex, Grid, âncoras, dimensionamento e invalidação.

### Marco 5 — Aplicação completa
Campos de texto, menus, dropdowns, rolagem e navegação por teclado.

### Marco 6 — Toolkit avançado
Listas, árvores, tabelas, abas, virtualização e animações.

### Marco 7 — Biblioteca distribuível
Testes, benchmarks, documentação, exemplos, versionamento e empacotamento.

---

## 10. Critérios globais de qualidade

### Arquitetura
- Módulos com responsabilidades claras.
- Sem dependências circulares desnecessárias.
- Widgets independentes da aplicação consumidora.
- Extensão por composição ou herança documentada.

### Interação
- Cliques respeitam a ordem visual.
- Foco previsível.
- Captura do mouse funciona durante arrastes e redimensionamentos.
- Componentes destruídos deixam de receber eventos.
- Menus e pop-ups não deixam foco ou captura presos.

### Layout
- Coordenadas locais e globais são tratadas corretamente.
- Clipping aninhado funciona.
- Redimensionamento não causa posições inconsistentes.
- Layout só é recalculado quando necessário.

### Estilo
- Temas podem ser trocados sem modificar widgets.
- Estados visuais são consistentes.
- Propriedades explícitas seguem a precedência documentada.

### Desempenho
- Há benchmarks reproduzíveis.
- Conteúdo extenso tem estratégia escalável.
- Operações caras não são repetidas sem necessidade.
- Otimizações são justificadas por medições.

### Manutenção
- API pública documentada.
- Exemplos executáveis.
- Testes cobrindo os subsistemas críticos.
- Mudanças incompatíveis registradas no changelog.

---

## 11. Riscos e mitigações

| Risco | Mitigação |
|---|---|
| API inconsistente entre widgets | Definir convenções antes de ampliar o catálogo |
| Layout complexo demais cedo | Começar com absoluto e Flex básico |
| Eventos duplicados | Centralizar despacho e definir propagação |
| Confusão entre foco e captura | Tratar os três conceitos separadamente |
| Ciclos na árvore | Validar relações pai/filho |
| Vazamento de estado gráfico | Restaurar estados gráficos relevantes |
| Campo de texto simplificado demais | Projetar seleção, cursor e Unicode explicitamente |
| Otimização prematura | Medir gargalos antes de complexificar |
| Escopo excessivo | Concluir o MVP antes dos recursos avançados |

---

## 12. Recursos fora do escopo inicial

Não bloquear o MVP com:

- Editor visual de interfaces.
- Docking avançado.
- Janelas nativas do sistema operacional.
- Sistema sofisticado de plugins carregados dinamicamente.
- Motor de animações complexo.
- Virtualização genérica de qualquer árvore.
- Integração completa com leitores de tela.
- Múltiplos backends gráficos.

Esses recursos poderão ser avaliados depois que o núcleo e a API estiverem estáveis.

---

## 13. Checklist de progresso

Mantenha este checklist atualizado durante o desenvolvimento. Marque uma tarefa como concluída somente após verificar a implementação e executar os testes relevantes.

### Preparação
- [x] Inspecionar repositório e ambiente.
- [x] Definir versões suportadas de LÖVE/Lua (LÖVE 12.0, LuaJIT).
- [x] Registrar decisões arquiteturais (38 decisões e as pendências em `love-gui/docs/architecture.md`; o gerenciamento de imagens segue como pendência registrada).
- [x] Criar exemplo mínimo executável (`love .`).
- [x] Documentar comandos de teste (`love . --test`).

### Núcleo e interação
- [x] Contexto e API pública (mínima: `GUI.new`, `Element`).
- [x] Árvore de elementos.
- [x] Ciclo de vida (entrada → update → layout → draw).
- [x] Entrada.
- [x] Eventos.
- [x] Hit-testing.
- [x] Foco (teclado).
- [x] Captura do mouse.

### Renderização e layout
- [x] Renderer.
- [x] Clipping aninhado.
- [x] Texto e fontes (cache e medição; edição na Fase 8).
- [x] Temas e estilos.
- [x] Layout absoluto.
- [x] Flex.
- [x] Grid.
- [x] Âncoras.
- [x] Invalidação de layout.

### Widgets e janelas
- [x] Container.
- [x] Label.
- [x] Button.
- [x] Checkbox/Radio/Toggle.
- [x] Slider/ProgressBar.
- [x] Janela e gerenciador.
- [x] Arraste e redimensionamento.
- [x] TextInput.
- [x] TextArea.
- [x] Dropdown e menus.
- [x] Listas e Scrollbar.
- [x] Tree, Table e Tabs.
- [x] Tooltip, Separator e Image.

### Qualidade e entrega
- [x] Navegação por teclado.
- [x] Animações básicas.
- [x] Testes unitários (árvore, contexto, entrada, renderização, temas, layouts, widgets, janelas, texto, widgets avançados, animação, teclado).
- [x] Testes de integração.
- [x] Modo de depuração.
- [x] Benchmark.
- [x] Documentação (`love-gui/docs/`: índice, primeiros passos, tutorial, FAQ, widgets, layouts, eventos, temas, teclado, animação, sintaxe, editor, arquitetura, testes, desempenho; referência da API no README).
- [x] Exemplos (galeria, 11 programas do tutorial, editor de texto, seletor de cores e editor de shaders).
- [x] Teste em projeto externo (copiado para outro projeto, com a pasta renomeada e empacotado em `.love`; ver `love-gui/docs/testing.md`).
- [x] Changelog e versão inicial (`CHANGELOG.md`, `LICENSE` MIT e versão `0.0.1` definidos; criar o commit e a tag do release fica a critério do usuário, regra 15).

---

## 14. Primeira tarefa para o agente

> *Registro histórico: esta tarefa foi concluída há muito tempo (ver §15).*

**Não implemente a biblioteca inteira imediatamente.**

Comece por:

1. Inspecionar o repositório e informar o que já existe.
2. Identificar a versão de LÖVE/Lua e quaisquer restrições do projeto.
3. Propor as decisões arquiteturais mínimas que ainda faltam.
4. Criar ou atualizar `README.md` e `docs/architecture.md`.
5. Implementar o menor núcleo executável: `gui.lua`, `core/context.lua` e `core/element.lua`, com um exemplo simples.
6. Adicionar testes ou verificações reproduzíveis para criação da árvore, adição/remoção de filhos e prevenção de ciclos.
7. Executar as verificações e reportar resultados reais.
8. Atualizar este documento com o progresso; não marcar etapas futuras como concluídas.

Ao terminar, informe:
- Arquivos criados ou alterados.
- Decisões arquiteturais tomadas.
- Como executar a demonstração e os testes.
- Resultados dos testes.
- Limitações conhecidas.
- Próxima tarefa recomendada.

**Resultado esperado da primeira tarefa:** um núcleo mínimo executável e documentado, pronto para receber o sistema de entrada e eventos na fase seguinte.

---

## 15. Estrutura do repositório e progresso

**Layout adotado:** a raiz do workspace contém `main.lua` e `conf.lua` (demo/inicialização); a biblioteca fica em `love-gui/` (uso: `require("love-gui.gui")`). README e docs da biblioteca ficam dentro de `love-gui/`. Alvo: LÖVE 12.0 + LuaJIT.

**Fase 1 (núcleo):** concluída em sua forma mínima — `gui.lua`, `core/context.lua`, `core/element.lua`, 10 testes passando via `love . --test`. `core/state.lua` e `core/utils.lua` não foram criados (sem necessidade ainda). Limitação: layout é só invalidação + hook `layoutSelf`; sem engines de layout. Próxima tarefa: Fase 2 (entrada, eventos, hit-testing, foco, captura).

**Fase 2 (entrada, eventos, foco):** concluída — `core/events.lua`, `core/input.lua`, `core/focus.lua`; 27 testes passando (`love . --test`); demo em `main.lua` (hover, clique com bubbling, arraste com captura, foco + texto, elemento desativado). Cobre os critérios de aceitação da fase. Fora do escopo: Tab, double-click, rolagem como ação padrão. Próxima tarefa: Fase 3 (renderer, clipping aninhado, texto) — `clipChildren` já afeta o hit-testing, falta o desenho respeitá-lo.

**Fase 3 (renderização e clipping):** concluída — `render/renderer.lua` (primitivas, pilha de clipping por scissor, estado gráfico) e `render/text.lua` (cache de fontes, medição); `Element:draw(r, ox, oy)` / `drawSelf(r, gx, gy)`. 42 testes passando (suíte completa), incluindo uma integração que desenha num Canvas real e confere os pixels recortados. `third-party/input.lua` (InputField) fica reservado para a Fase 8; `third-party/bump.lua` não é usado no núcleo (candidato a Fase 9/12). Limitação: scissor é retangular e não usa transformações do LÖVE. Próxima tarefa: Fase 4 (temas e estilos).

**Fase 4 (temas e estilos):** concluída — `render/theme.lua`, `render/style.lua`, `themes/{classic,dark,light}.lua`, `ctx:setTheme`, `el:getStyle`; precedência e formato em `docs/themes.md`. Inclui `render/ninepatch.lua` (+ `r:ninePatch`) como base para sprites. Pacotes de tema com sprites (`themes/win98/theme.lua`, `themes/flat/theme.lua`): manifesto com `skins` por estado, `Style.drawBackground`, `Theme:getSkin`. 61 testes passando. Skins de partes no win98 (checkbox, radio, slider, progresso com `fillTile`, scrollbar, dropdown, setas da árvore, abas, menu, botão fechar; propriedades em `docs/themes.md`; `Renderer:ninePatch` sem cor agora usa branco em vez de herdar a cor anterior); `SpinBox` (`widgets/spinbox.lua`, sobre TextInput; usa `spinbox_updown` no win98); 257 testes. Pendente: ladrilhamento geral no 9-patch, margens de conteúdo, herança de estilo pela árvore, mapeamento dos sprites `Button01a_*` do flat aos estados (suposição). Flat ampliado: checkbox/radio/toggle/slider/progresso/dropdown/list/menu/tabs/botão fechar com sprites (Toggle ganhou suporte a `skin`); flat passou a usar as spritesheets (`themes/flat/atlas.lua`) e o tema compartilha a textura por caminho; janela azul com banner de título, slider com `fillSkin`, `SpinBox` com `spinSplit` e estilo `textarea`; barra de título flutuante (`titlebar.floatOffset`, `Window:getFloatOffset`); 260 testes; conferido por captura de tela. Tema `cs2d` (F6 no demo; `themes/cs2d/theme.lua` com os BMPs do CS2D): janelas translúcidas e arredondadas em cinza, campos/abas/listas escuros com borda clara, botão com degradê no topo que acende gradualmente no hover (`Button` `glowSkin`/`glowSpeed`, `self.glow`), skins com `mask` (luminância→alfa), `markSkin` do checkbox sem skin de caixa, `arrowText` do dropdown; 262 testes; conferido por captura de tela contra as duas telas de referência (Server e Map). Pendente: ícones de minimizar/maximizar do tema, fonte do CS2D, hover distinto do botão fechar. Próxima tarefa: Fase 5 (layouts).

**Fase 5 (layouts):** concluída — `layout/{base,constraints,absolute,anchors,flex,grid}.lua`, `el:setLayout/setLayoutProps/getPreferredSize`, `GUI.layout.*`; documentação em `docs/layouts.md`. 81 testes passando (`love . --test`): header/conteúdo/footer em Flex que se reorganiza ao redimensionar, Grid (fixo/auto/fr, spans), âncoras, auto-size, min/max, containers vazios, aninhamento com clipping e ausência de relayout perpétuo. Limitações: spans não afetam trilhas `auto`; anchors só em px. Próxima tarefa: Fase 6 (Container, Label, Button, etc.).

**Fase 6 (widgets básicos):** concluída — `widgets/{widget,container,label,separator,button,checkable,checkbox,radio,toggle,image,progress_bar,slider,tooltip}.lua`, exportados em `GUI.*`; estilos novos em `themes/classic.lua`; `ctx:getRenderer()`; documentação em `docs/widgets.md`; formulário de configurações no `main.lua`. 104 testes passando (`love . --test`): clique/teclado/captura, desativado sem ação, grupos de rádio, arraste do slider, tooltip com atraso, layout e desenho do formulário em classic/dark/light. Limitações: slider só horizontal; skins de sprites só para `button`; tooltip é filho da raiz; Tab é da Fase 11. Próxima tarefa: Fase 7 (janelas).

**Fase 7 (janelas):** concluída no escopo principal — `window/{manager,window,titlebar,controls}.lua`, `ctx:getWindowManager()/createWindow`, `GUI.Window/WindowManager`; ordem visual e janela ativa (`activate`/`deactivate`), clique traz à frente, arraste pela barra com captura e limite de área, redimensionamento por 8 alças (bordas e cantos) com `minW/minH/maxW/maxH`, estados normal/maximizada/minimizada (`statechange`, duplo clique na barra), botões fechar/minimizar/maximizar, `close` cancelável, destruição segura; documentação em `docs/widgets.md`. 137 testes passando (`love . --test`) e conferência visual por captura de tela em dark/classic/win98/flat. Limitações/pendências: barra ativa×inativa sem distinção nos temas com sprites; modal, sempre-no-topo, barra de tarefas interna e persistência de geometria (extensões); teclado é da Fase 11. A demonstração de aceitação do MVP (janela com campo de texto) depende da Fase 8. Próxima tarefa: Fase 8 (texto e edição: `TextInput` sobre `third-party/input.lua`).

**Fase 8 (texto e edição):** concluída — `widgets/text_input.lua` e `widgets/text_area.lua` (adaptadores finos sobre `third-party/input.lua`), `GUI.TextInput/TextArea`, estilo `input` com `selection`/`placeholder`; documentação em `docs/widgets.md`; janela "Editor" no `main.lua` (demonstração de aceitação do MVP). 153 testes passando (`love . --test`, `testing/test_text.lua`): digitar, Backspace/Delete Unicode, seleção por arraste com captura, Enter/submit, readOnly/desativado, maxLength, placeholder, password, rolagem horizontal, quebra na TextArea, campo dentro de janela. Revisão pós-fase: `TextInput` liga/desliga `love.keyboard.setTextInput` com o foco; barra de título do win98 corrigida (altura 18, borda 4, sem retângulo `checked` sólido; ativa e inativa ficam iguais, pois o tema só tem uma textura). 155 testes. Limitações: pré-edição IME não testada, retângulo do IME não acompanha janela movida, clipboard e histórico dependem do InputField e não têm teste automatizado (precisam de `love.system`/teclas modificadoras reais), sem menu de contexto, rolagem da TextArea só pela roda/cursor (sem Scrollbar até a Fase 9). Não conferido visualmente por captura de tela. Próxima tarefa: Fase 9 (Scrollbar, List, Dropdown, Menu, Tabs, Tree, Table).

**Fase 9 (widgets avançados):** concluída — `widgets/{scrollbar,rows,list,list_view,tree,table,menu,dropdown,tabs}.lua`, exportados em `GUI.*` (`GUI.RowView` é a base de List/Tree/Table); estilos `scrollbar/list/tree/table/menu/dropdown/tabs` em `themes/classic.lua`; documentação em `docs/widgets.md`; janela "Componentes" no `main.lua`; `testing/helpers.lua` (love.graphics falso compartilhado) e `testing/test_widgets_adv.lua`. 189 testes passando (`love . --test`): virtualização (só as linhas visíveis são desenhadas), seleção única/múltipla (Ctrl/Shift/Ctrl+A), teclado, ordenação de tabela, expansão de árvore com seleção por nó, menus com submenu, captura/foco devolvidos ao fechar, clique fora engolido, dropdown, abas com conteúdo independente, integração em janela e desenho em classic/dark/light. Conferido visualmente por captura de tela em dark, win98 e flat. Decisões: linhas de altura fixa (necessário para virtualizar); `ListView` = contêiner rolável de widgets arbitrários, `List` = orientada a dados; Menu captura mouse+teclado enquanto aberto (modelo de popup modal). Limitações: Table sem rolagem horizontal nem redimensionar colunas; Tabs rola o cabeçalho com setas e roda quando as abas não cabem (pós-Fase 9; 375 testes); sem `MenuBar`, mnemônicos nem ícones; sem seleção por arraste; a roda do mouse é tratada, mas não há foco por Tab (Fase 11). Próxima tarefa: Fase 10 (animações) — ou consolidar testes de integração/modo de depuração (Fase 13) antes.

**Fase 10 (animações):** concluída — `render/animation.lua` (Animator/Tween, easings, delay, `onComplete`, cancelar/finalizar), `ctx:animate`/`el:animate`, `GUI.Animation`; `Element.opacity` via `Renderer.alpha`; animações de elementos destruídos são canceladas; ordem do quadro: entrada → update → animações → layout → draw; documentação em `docs/animation.md`. 201 testes passando (`love . --test`, `testing/test_animation.lua`). Limitações: sem sequências, sem transições automáticas nos widgets, layout automático sobrescreve x/y/w/h animados. Não conferido visualmente. Próxima tarefa: Fase 11 (teclado e acessibilidade: Tab/Shift+Tab, atalhos, foco visual).

**Fase 11 (teclado e acessibilidade):** concluída — `accessibility/keyboard.lua` (atalhos `ctx.keyboard:bind("ctrl+s", fn, { scope, repeatable })` + ação padrão de Tab) e `accessibility/navigation.lua` (ordem de foco em árvore, circular, escopo por `focusScope`, `tabStop=false`); `Window` é escopo de Tab; `Input:keypressed` roda atalhos/Tab só se a tecla não foi consumida; indicador de foco (`Element:drawFocusRing`, estilo `focusColor`, visível só após uso do teclado via `focus.visible`, `focusRing=false` em TextInput/TextArea); `GUI.Keyboard/Navigation`; documentação em `docs/keyboard.md`. 221 testes passando (`love . --test`, `testing/test_keyboard.lua`). Limitações: botões da barra de título são só do mouse; sem mnemônicos, `tabIndex` numérico nem leitor de tela; indicador de foco não conferido visualmente por captura de tela; demo `main.lua` não ganhou atalhos. Próxima tarefa: Fase 12 (benchmark) ou Fase 13 (testes de integração/modo de depuração).

**Fase 12 (desempenho):** concluída — `testing/benchmark.lua` (`love . --bench [filtro]`: layout completo, layout ocioso, update, hit-test e draw com `love.graphics` real, mais KB alocados por chamada; 7 famílias de cenários de 83 a 8000 elementos, listas de 100 mil itens e tabela de 50 mil linhas); resultados de referência e instruções em `docs/performance.md`. Otimizações guiadas pela medição: (1) layout do Grid era quadrático (`place` reexaminava a grade desde a linha 1 e `offset` somava trilhas por item) — 2000 células 28,7→1,1 ms, 8000 células 453→5,1 ms; (2) `Style.resolve` alocava uma tabela de estados por propriedade — alocação por quadro no `draw` 470 KB→0,5 KB. 223 testes passando (`love . --test`; +2 de regressão do Grid). Ociosos (nada sujo) custam ~0 e listas/tabelas virtualizadas custam o mesmo com 100 ou 100 mil itens. Limitações: o benchmark não tem asserções de tempo (varia por máquina), só imprime; sem cenários de `TextArea` longa nem `Tree` grande; relayout completo ainda aloca ~0,5 KB/elemento; sem cache de estilo resolvido nem de medição de texto (sem gargalo medido). Próxima tarefa: Fase 13 (testes de integração e modo de depuração).

**Fase 13 (testes e depuração):** concluída — `render/debug.lua` (`gui:setDebug(true|opções)`, `GUI.Debug.dump/describe/path/effectiveClip`; overlay com limites, elemento sob o cursor, clip efetivo, foco, captura e painel de informações; F12 no demo), `testing/test_integration.lua` (9 cenários: janela do MVP com digitar/clicar/mover/redimensionar, janelas sobrepostas, clipping, Tab em janela, dropdown e menu com devolução de foco/captura, fechar janela, troca de tema, abas com lista virtualizada) e `testing/test_debug.lua` (8 testes, um com `love.graphics` real); documentação em `docs/testing.md`. 241 testes passando (`love . --test`). Limitações: overlay sem ordem de desenho nem custo por elemento; o aspecto visual do overlay só foi conferido por pixel (contorno de foco), não por captura de tela; cobertura de clipboard/IME continua sem teste automatizado. Próxima tarefa: Fase 14 (documentação, exemplos, changelog, teste em projeto externo).

**Extensão pós-Fase 13 — `overflow`:** `Container` ganhou `overflow`/`overflowX`/`overflowY` (`visible|hidden|auto|scroll`), `setOverflow/scrollTo/scrollBy/scrollIntoView/getScrollRange` e evento `scroll`; o núcleo aplica `scrollX/scrollY` ao desenho, hit-test e posição global; `Element:applyLayout` (gancho) e `layoutIgnore` nos engines; o engine recebe o tamanho do conteúdo, então os filhos não são comprimidos. `testing/test_overflow.lua` (15 testes); 282 testes passando (`love . --test`); janela "Overflow" no demo; documentação em `docs/layouts.md`. Limitações: barras sobre a borda do container; Tab não rola até o foco; List/Tree/Table/ListView mantêm a rolagem própria. Não conferido visualmente por captura de tela.

**Extensão pós-Fase 13 — janelas modais:** `window/backdrop.lua`, `Window:setModal/isModal`, `WindowManager:showModal/hideModal/getModal` e prop `modal = true` em `createWindow`; um véu bloqueia o mouse nas janelas de trás, só a modal é ativável, modais empilham, o foco entra na modal e volta ao fechar, evento `outsideclick`. 3 testes novos em `testing/test_window.lua`; 285 testes passando (`love . --test`); janela "Modal" no demo; documentação em `docs/widgets.md`. Limitações: só bloqueia o que está no `WindowManager` (widgets filhos diretos da raiz seguem ativos); atalhos globais sem `scope` não são bloqueados; sem helper de diálogo de confirmação; não conferido visualmente por captura de tela. Observação: numa execução isolada, 10 testes de `test_keyboard`/`test_integration` falharam sem causa identificada e passaram em 5 repetições seguintes (e sem as mudanças da modal); suspeita de dependência do estado real do teclado (`love.keyboard`), não investigada.

**Extensão pós-Fase 13 — índice espacial para containers roláveis:** `core/spatial.lua` (hash em grade de índices de filhos, consulta ordenada e em cache), usado por `Container` com `overflow` ativo e `Container.indexThreshold` (64) ou mais filhos; `Element:draw` e `Input` (hit-test) percorrem só os filhos visíveis quando `childIndex` existe e o layout está limpo; inspirado no `scrollpanel` do ts2d. Cenário `scroll_panel` (5 mil, 20 mil e 50 mil filhos) no benchmark; aos 50 mil filhos o hit-test foi de 1,02 para 0,005 ms e o desenho de 8,0 para 3,9 ms, ao custo de um relayout completo mais caro (5,3 → 16,4 ms); resultados em `docs/performance.md`. 8 testes novos em `testing/test_overflow.lua`; 299 testes passando (`love . --test`). Limitações: `update` não é filtrado; o índice é reconstruído por inteiro a cada layout; vale só para `Container` com `overflow`; alterar `x/y/w/h` direto não invalida o índice.

**Extensão pós-Fase 13 — modelo de caixa:** `Element` ganhou `borderWidth`, `padding` e `margin` (número ou `{left, top, right, bottom}`), `setPadding/setBorderWidth/setMargin`, `getInsets/getContentRect/getGlobalContentRect/getClipRect`; Flex, Grid e Anchors usam borda + padding do elemento (precedência sobre o `padding` do engine) e `el.margin` (sobre `layoutProps.margin`); `clipChildren`, hit-test e `Debug.effectiveClip` recortam por dentro da borda. `w/h` é sempre border-box. `testing/test_box.lua` (10 testes); 319 testes passando (`love . --test`); documentação em `docs/layouts.md`. Limitações: borda/padding só do tema não ocupam espaço; sem `content-box` nem colapso de margens; margem ignorada no Absolute; com `overflow` as barras ficam sobre a borda; não conferido visualmente por captura de tela. Demo interativo na página "Layout" da galeria (cartão "Modelo de caixa": sliders de `borderWidth`, `padding`, `gap` e margem do item B, seletor de `direction`, camadas coloridas e medidas em tempo real); conferido por captura de tela em dark (row e column), não em temas com sprites.

**Extensão pós-Fase 13 — estatísticas de desempenho e correção do overlay:** `render/stats.lua` (FPS, ms por quadro, memória do Lua via `collectgarbage("count")` e alocação aproximada em KB/s, média em janelas de 0,5 s); aparece na barra de status da galeria e como primeira linha do painel de debug (opção `stats`, ligada por padrão; só mede com o debug ligado). O overlay de debug passou a seguir rolagem, recorte e índice espacial (antes os contornos ficavam parados em containers rolados). `testing/test_stats.lua` (5 testes) e 1 teste novo em `test_debug.lua`; 325 testes passando; conferido por captura de tela em dark. Limitação: a alocação é um piso (o que o coletor libera no meio do quadro não é descontado).

**Fase 14 (documentação) — anotações para editor (parcial):** `meta/types.lua` (tipos compartilhados) e anotações LuaCATS (`---@class/@field/@param/@return`) em `gui.lua`, `core/`, `widgets/`, `window/`, `layout/`, `render/` e `accessibility/`; `GUI.<Widget>Props` para as props de cada construtor e campo `new` tipado por classe; `init.lua` devolve o tipo `GUI`; guia em `docs/editor.md`. Conferido com `lua-language-server --check` (tipos fluem de `GUI.new` até `win:add(widget)` e valores inválidos de `align`/`direction` são acusados) e `love . --test` (330 passando, nenhuma mudança de comportamento: só comentários, uma assinatura explícita em `Context:mouse*/key*/wheelmoved/textinput`, `Layout:apply/measure(container)` e a variável `GUI` em `init.lua`). Limitações: `third-party/` e `testing/` não anotados; vocabulário de estilo é livre (`GUI.StyleTable` lista só o comum); sem verificação automática das anotações na suíte. Pendente da Fase 14: README completo/API, exemplos, CHANGELOG/versão, teste em projeto externo (a pedido do usuário, testes de biblioteca ficam para depois).

**Apps de exemplo mais complexos:** `love-gui/examples/apps/text_editor.lua` (barra de menus com `Menu`, `TextArea`, localizar/substituir, abrir/salvar em `love.filesystem` na pasta `documentos/`, diálogos modais, confirmação de alterações não salvas, zoom, quebra de linha, tema, status com linha/coluna/palavras e atalhos) e `love-gui/examples/apps/color_picker.lua` (widgets próprios `SVPlane`, `Bar` e `Swatch` desenhados com shader via `Renderer:image`, sliders RGB/HSV/alfa, hex, formatos CSS/HSL/LÖVE copiáveis, harmonias, contraste WCAG e paleta). Executam com `love . editor` e `love . picker` (sem argumento, a galeria). `testing/test_apps.lua` (8 testes: busca/substituição, conversões de cor, sincronização dos controles); 345 testes passando; conferidos por captura de tela em dark. Limitações: o editor tem um único documento (sem abas), sem desfazer pelo menu (Ctrl+Z/Y funcionam no campo) e o seletor não tem conta-gotas de tela; os widgets customizados do seletor ainda não estão na biblioteca.

**Extensão — `MenuBar` e `FileDialog`:** `widgets/menubar.lua` (barra de menus com troca por hover/setas, itens dinâmicos, mnemônico via `openByMnemonic`; `Menu` ganhou os ganchos `outsideMove`/`sideNav`; estilo `menubar` em `themes/classic.lua`) e `widgets/file_dialog.lua` (`GUI.FileDialog.show`: abrir/salvar/pasta, filtros, confirmação de sobrescrita, adaptador de sistema de arquivos `loveFs`). O editor de exemplo passou a usá-los. `testing/test_menubar.lua` (9 testes); 354 testes passando; conferido por captura de tela em dark e win98. Limitações: Alt sozinho não ativa a barra; o diálogo só enxerga o que `love.filesystem` enxerga (outras pastas exigem adaptador próprio); sem seleção múltipla nem criar pasta; temas de sprites usam o fundo liso da barra.

**Apps como janelas na galeria:** `text_editor.build(gui, { window = {...} })` e `color_picker.build(gui, { window = {...} })` criam uma `GUI.Window` e a devolvem (atalhos com `scope` na janela; o editor pergunta antes de fechar com alterações não salvas e usa `win:setTitle`). A página "Janelas" da galeria ganhou o cartão "Aplicativos" com um botão para cada app (cada clique abre uma janela nova). 355 testes passando; conferido por captura de tela. Limitação: a galeria muda o tema para todas as janelas; vários editores abertos compartilham a pasta `documentos/`.

**Extensão — `ComboBox`:** `widgets/combobox.lua` (sobre `TextInput`: campo editável com botão de seta que abre um `Menu` de opções; eventos `change`/`submit`/`select`; estilo `combobox` em `themes/classic.lua`, `arrowSkin` no flat, `arrowText` no cs2d, painter da seta no win98css). `testing/test_combobox.lua` (8 testes); cartão na página "Entradas" da galeria; documentação em `docs/widgets.md`. Limitações: com a lista aberta o `Menu` captura o teclado (não se digita nem se filtra as sugestões enquanto se escreve); não conferido visualmente por captura de tela nos temas. **Tema `win98` (sprites do Godot) removido:** `themes/win98/` apagada; a fonte MS Sans Serif, que o `win98css` usa, foi movida para `assets/fonts/microsoft_sans_serif.ttf`; testes específicos do win98 removidos. Os registros históricos acima que citam `win98` descrevem o estado da época.

**Galeria de widgets (demo):** o `main.lua` agora só monta `love-gui/examples/showcase.lua` — barra superior com seletor de tema, categorias à esquerda (Início, Botões e seleção, Entradas, Listas e dados, Menus e avisos, Layout, Janelas, Núcleo), uma página rolável por categoria com cartões por widget e barra de status. Substitui o demo anterior (caixas soltas e janelas sobrepostas). Conferido por captura de tela em dark, light, win98, flat e cs2d; 299 testes passando.

**Tema `win98css` (Windows 98 só com código):** tema embutido em `themes/win98css/` (sem texturas; aparece no seletor da galeria): `theme.lua` (cores, gradientes ativo/inativo, estilos), `draw.lua` (painters: chanfros, xadrez, indicadores, setas) e `pixmaps.lua` (pixel art). Decisão arquitetural: a lógica de como um tema se desenha fica na pasta dele; o núcleo ganhou só o mecanismo de **painters**: `Style.paint(el, r, prop, x, y, w, h, info)` chama a função `prop` do estilo (`paint`, `arrowPaint`, `trackPaint`, `thumbPaint`, `indicatorPaint`, `spinPaint`, `bodyPaint`/`tabPaint`, `headerPaint`, `glyphPaint`, `focusPaint`...), com herança e estados como qualquer propriedade; `Style.drawBackground` tenta `paint` antes da skin, `Style.drawBorder` usa `borderPaint`. Os widgets só ganharam uma chamada de gancho por parte (~70 linhas no total) mais as props genéricas `pressedOffset` e `disabledShadow`. O `Renderer` ganhou apenas primitivas neutras: `bitmap`, `gradient`, `dotRect` e `printInShadow`. Janela inativa: degradê cinza (estado base do estilo `titlebar`) e ativa azul (`checked`). Documentação em `docs/themes.md`; `testing/test_win98css.lua` (16 testes, vários com pixels num Canvas real) e 390 testes passando; conferido por captura de tela (controles, listas, galeria inteira, menu e editor). Limitações: sem hover nos botões (como o Windows 98), menus e barra de menus planos, fonte regular com negrito simulado no título (a bold do pacote win98 quebra o travessão), setas do spin/dropdown num só desenho, sem barra de rolagem desativada em cinza. Pendente: tipar os painters em `meta/types.lua`.

**Imagens:** `Image` ganhou `path`, `filter` (linear/nearest), `region` (trecho de atlas), `fit = "cover"` e `align`; `testing/test_image.lua` (9 testes); página "Imagens" na galeria (`examples/showcase.lua`, imagens geradas em `examples/sample_images.lua`) conferida por captura de tela em dark e light; 308 testes passando. Limitação: `cover`/`none`/`region` recortam por scissor retangular (sem cantos arredondados) e `region` não valida limites contra o tamanho da imagem.

**Shaders em imagens:** `Image` ganhou `shader`, `uniforms` (tabela ou função) e `setShader`; `time` (segundos) e `size` são enviados sozinhos se o shader os declara; `Renderer:image` aceita um shader e restaura o anterior. 5 testes novos em `testing/test_image.lua` (um compila um shader real e confere pixels num Canvas). Galeria: cartões "shader" e "shader + region + cover" com 7 shaders de exemplo (`examples/sample_shaders.lua`: grayscale, sepia, invert, wave, pixelate, chromatic, pulse) e slider de `amount`, conferidos por captura de tela. Limitação: o shader vê a imagem inteira (uv de 0 a 1 do atlas), não só a `region`; sem animação contínua automática além de `time`.

**Extensão pós-Fase 13 — Flex `wrap`:** `layout/flex.lua` ganhou `wrap`, `crossGap` e `alignContent` (quebra em linhas/colunas, grow/justify por linha, medição de altura automática com a largura atual). 5 testes novos em `testing/test_layout.lua`; 337 testes passando. Limitações: `alignContent` só `start/center/end/stretch`; sem `wrap-reverse`; o tamanho medido depende da largura atual do container (sem convergência em dois passes); sem demo na galeria nem captura de tela.

**Extensão — `CodeEditor` e realce de sintaxe:** `widgets/code_editor.lua` (sobre `TextInput`: fonte monoespaçada, calha de números de linha, linha atual, Tab/Shift+Tab, Enter com recuo, Ctrl+/) e `syntax/{init,lua,javascript,json,xml,bbcode}.lua` (lexers por linha com estado entre linhas, cache por linha e lexing sob demanda; `GUI.Syntax.register` para novas linguagens). `TextInput` ganhou os ganchos `_leftInset/_drawUnder/_drawLine/_drawOver`; estilo `code` no `classic`; a fonte Noto Sans Mono foi movida de `themes/` para `assets/fonts/` (recursos que não são de um tema). `testing/test_code_editor.lua` (16 testes); 373 testes passando (`love . --test`); cartão na página "Entradas" da galeria; conferido por captura de tela em dark e light; documentação em `docs/syntax.md`. Limitações: sem quebra de linha, sem fechamento automático de colchetes, busca ou dobra; lexers aproximados (sem `${}` de template JS nem `<script>` em HTML); linhas > 1000 bytes sem realce; temas com sprites não foram conferidos; o nome `CodeEditor` é provisório.

**Extensão — `LogView` e `Console`:** `widgets/log_view.lua` (log de texto com níveis, `maxLines`, `autoScroll`, `showTime`, linhas multi-linha, Ctrl+C copia seleção; sobre `RowView`, virtualizado; estilo `log` em `themes/classic.lua`) e `widgets/console.lua` (`LogView` + campo de comando com histórico Cima/Baixo, `register(name, fn, help)`, `help`/`clear`, evento `command`; `Console.window(gui, props)` devolve `(janela, console)`). `testing/test_console.lua` (9 testes); 407 testes passando. Limitações: sem quebra de linha longa (rola na horizontal; a largura máxima só cresce até `clear`), sem autocompletar com Tab, sem cores por trecho (uma cor por nível), cartão "Console" na página "Janelas" da galeria e seção em `docs/widgets.md`; não conferido por captura de tela.

**Extensão — `Carousel`:** `widgets/carousel.lua` (apresentação de slides: slides arrastáveis com resistência nas pontas e arremesso, bolinhas de navegação embaixo no centro, setas opcionais, autoplay com `interval`/`loop`, pausa com o mouse em cima/arraste/`pause()`, teclado ←/→/Home/End, evento `change`; usa `scrollX` do núcleo e `animate`; estilo `carousel` em `themes/classic.lua`). `testing/test_carousel.lua` (20 testes); 430 testes passando (`love . --test`); cartão na página "Menus e avisos" da galeria; documentação em `docs/widgets.md`. Limitações: o autoplay volta ao início deslizando de volta (sem rotação infinita), sem "peek" do slide vizinho, transição só horizontal; o arraste não começa se um widget dentro do slide (botão, slider) já capturou o mouse; não conferido por captura de tela nem nos temas com sprites.

**Extensão — `Accordion`:** `widgets/accordion.lua` (seções recolhíveis com cabeçalho clicável e corpo recortado com transição de altura; `multiple`, `collapsible`, `duration`, `gap`; `addSection/setOpen/toggle/expandAll/collapseAll/removeSection`; evento `toggle`; teclado ↑/↓/Home/End/Enter/Espaço; com uma só seção serve de collapsible; estilo `accordion` em `themes/classic.lua`). `testing/test_accordion.lua` (17 testes); 447 testes passando (`love . --test`); cartão na página "Menus e avisos" da galeria; documentação em `docs/widgets.md`. Limitações: seta de retângulos (sem rotação animada), sem rolagem interna com `h` fixo, o corpo é medido de novo a cada layout; não conferido por captura de tela nem nos temas com sprites.

**Extensão — ícones:** `assets/icons/{fatcow,food}.png` + `.lua` (atlas 16×16 com 3935 e 64 ícones; os PNGs soltos foram removidos, só o atlas é mantido), `render/icons.lua` (`GUI.Icons`: resolução por nome ou `conjunto:nome`, `register`), `Renderer:icon`, prop `icon` no `Button` e nos itens de `Menu`; créditos do FatCow (CC BY 3.0) e do Pixel Food (Henry Software, CC0) em `CREDITS.md`. `testing/test_icons.lua` (19 testes, um com `love.graphics` real conferindo pixels do atlas); `Renderer:iconText` (ícone + texto alinhados) aplicado em `Label`, `List` (`item.icon`/`getIcon`), `Tree` (`node.icon`), `Table` (`col.icon(row)`/`headerIcon`), `Tabs` (`addTab(..., icon)`/`setTabIcon`) e barra de título da `Window` (`icon`); 462 testes passando; documentação em `docs/widgets.md`. `Checkbox`/`Radio`/`Toggle` (`icon`), opções de `Dropdown`/`ComboBox` (`{ text, icon }`) e cabeçalhos do `Accordion` (`opts.icon`/`setIcon`) também aceitam ícone (466 testes). Limitações: o `ComboBox` só mostra o ícone na lista, não no campo; sem script para acrescentar ícones ao atlas; página "Ícones" na galeria (navegador filtrável dos 4 mil ícones, botões, labels, abas, List/Tree/Table, menu e janela com ícone), conferida por captura de tela em dark; só nesse tema.

**Extensão — `GraphEditor`:** `widgets/graph_editor.lua` (editor de grafos de nós estilo Blender/Shader Graph: nós como dados com portas tipadas de entrada/saída, ligações em Bézier, pan com botão do meio/direito, zoom na roda ancorado no cursor, seleção em caixa, arraste de nós em grupo com `snap`, ligar arrastando entre portas em qualquer sentido, pegar a ponta de uma entrada ligada, `linkrelease` ao soltar no vazio, recusa de tipos incompatíveis e de ciclos, entrada única salvo `multi`, `readOnly`, `fit`, corpo do nó desenhável via `node.draw`; Delete/Ctrl+A/Home); `Renderer:line` e `Renderer:circle` (primitivas neutras); estilo `graph` em `themes/classic.lua`; `testing/test_graph_editor.lua` (35 testes); 500 testes passando (`love . --test`); página "Grafos" na galeria (`examples/showcase.lua`) conferida por captura de tela em dark; documentação em `docs/widgets.md`. Limitações: sem agrupamento/comentários, reroute, minimapa nem desfazer; o corpo do nó é só desenho (sem widgets editáveis dentro); uma ligação selecionável por vez; texto some com zoom < 0,45; hit-test de ligações e `canConnect` são lineares no número de ligações; só conferido visualmente no tema dark.

**App de exemplo — editor de shaders por nós:** `love-gui/examples/apps/shader_graph.lua` (lógica pura: 31 tipos de nó em 6 categorias — UV, tempo, número, cor, textura, matemática, vetor, ruído com oitavas, Voronoi, xadrez, HSV...; tipos float/vec2/vec3/color com nós "genéricos" que sobem ao maior tipo ligado e float que vira vetor; `compile(nodes, links)` percorre o grafo a partir do nó Saída, detecta ciclos/tipos incompatíveis e gera um shader de imagem do LÖVE; 5 exemplos; `encode/decode` para salvar e abrir sem executar código) e `shader_editor.lua` (`GraphEditor` + paleta em `Accordion`, pré-visualização ao vivo com `time`, abas Propriedades (inspetor com sliders dos parâmetros e das entradas sem ligação) e GLSL (`CodeEditor`), menu de nós compatíveis ao soltar uma ligação no vazio, Exemplos/Novo/Abrir/Salvar (`FileDialog`, pasta `shaders/`, extensão `.sg`), Copiar GLSL, Animar). Lexer novo `syntax/glsl.lua`. Executa com `love . shader` e como botão "Editor de shaders" na página "Janelas" da galeria. `testing/test_shader_graph.lua` (32 testes; todo nó e todo exemplo são compilados de verdade com `love.graphics.newShader`); 532 testes passando; conferido por captura de tela em dark. Decisão: o hash do ruído é o "sem seno" de Hoskins (o primeiro, com `fract(p * k)`, gerava faixas em coordenadas grandes, achado numa captura). Limitações: um único shader de imagem (sem vertex/mesh), sem desfazer, sem nó de grupo/subgrafo nem de loop, erros de GLSL só aparecem como texto na barra de estado (sem destacar o nó), só 3 texturas embutidas (as de `sample_images.lua`), conferido apenas no tema dark.

**Preparação para distribuição (licenças e changelog):** `love-gui/LICENSE` (MIT, cobre só o código), `love-gui/CHANGELOG.md` (seção "Não lançado"; versão no código segue `0.0.1`) e `love-gui/CREDITS.md` ampliado (fontes, `third-party/` e arte dos temas). A fonte MS Sans Serif (proprietária) foi removida; o `win98css` usa a Roboto (`assets/fonts/Roboto-Regular.ttf`, 12 px). O executor de testes passou a fixar `love.keyboard.isDown` em `false` (causa provável da falha intermitente de `test_keyboard`/`test_integration`: Shift/Ctrl reais pressionados; não reproduzida, correção não confirmada por repetição). 532 testes passando. **Pendências de licença:** os BMPs do tema `cs2d` (Unreal Software, freeware, sem licença declarada para reuso; pedir permissão) e os sprites do tema `flat` (autoria desconhecida) precisam ser confirmados antes de distribuir; a Roboto de 2011 foi tratada como Apache 2.0 (conferir). Ainda pendentes: README completo/API, exemplos finais, teste em projeto externo, escolha da primeira versão.

**Temas: remoção do `flat`, novo `sproutlands` e arte fora do repositório:** o tema `flat` (sprites `UI_Flat_*`, de origem desconhecida) foi removido, com seus testes. Novo pacote `themes/sproutlands/theme.lua` (Sprout Lands UI, Cup Nooble): botões, campos, painel, janela, abas, checkbox, rádio, toggle, slider, progresso, dropdown, lista e menu com sprites; a fonte do pack não tem acentos, então usa a Jersey 10 (OFL, `assets/fonts`). Licença do pack: sem redistribuição e só uso não comercial; por isso o `.gitignore` deixa de fora os PNGs/fonte do pack e os `.bmp` do `cs2d` (arquivos mantidos no disco; os `.bmp` saíram do índice do git, pendente de commit). Mecanismo novo: manifesto com `requires = { arquivos }`, `Theme.missingFiles`, `Theme.list()` omite temas sem os arquivos e `Theme.find` explica o que falta; `testing/helpers.lua` ganhou `themesWithPacks`. Versão definida como `0.0.1` (`CHANGELOG.md` com a seção `[0.0.1]`). 530 testes passando, com e sem os arquivos dos pacotes. Limitações do `sproutlands`: sem scrollbar/tree/spinbox com sprites; os estados dos botões (colunas 1-3) são suposição; conferido por captura de tela só numa janela de teste, não na galeria nem em todos os widgets.

**Correção de precedência de estilo:** um `bg` explícito em `el.style` (ou na variante de um estado ativo) agora vence a skin e o painter do tema em `Style.drawBackground` e em `Style.skin` (`Style.hasOwnBackground`); se a instância também define `skin`/`paint`, esses valem. Causa: em temas com sprites, o painel do tema cobria a cor dos slides do Carousel da galeria. Teste novo em `testing/test_theme.lua` (531 passando); conferido por captura de tela no `sproutlands`. Efeito colateral aceito: `style = { bg = ... }` num widget com skin (botão, campo) passa a desenhá-lo sem a skin, com cor lisa.

**Verificação pós-0.0.1 (projeto externo, passada visual, `docs/events.md`):** a biblioteca (`git archive` de `love-gui/`) foi copiada para um projeto LÖVE separado e funcionou com `require("love-gui")` (janela, widgets, clique, troca de tema; `sproutlands` sem arte falha com mensagem clara). Passada visual por captura de tela da galeria inteira em `light`, `win98css` e `sproutlands`: corrigidos no `sproutlands` os títulos ilegíveis (nova cor `heading`, fallback `accent`) e o texto do GraphEditor (fonte menor, cabeçalho branco). `docs/events.md` criado (conferido contra os `emit` do código); `getting_started.md` não foi criado, pois `docs/tutorial.md` já cobre. Licenças: usuário confirmou Roboto = Apache 2.0 e retirou os BMPs do `cs2d` (o `theme.lua`, a fonte e `examples/cs2d1024px.png` ainda são referenciados; decidir se o tema sai de vez). 531 testes passando. Pendente: README com referência de API, conferir `light`/`win98css` nas demais páginas com mais atenção (só Menus, Entradas e Grafos foram vistas), a descrição do cartão do GraphEditor no `sproutlands` ganhou um espaço extra abaixo (não investigado).

**Passada visual da galeria (light, win98css, sproutlands) e correção do Flex:** as 11 páginas foram capturadas nos três temas e conferidas (Início, Botões, Entradas, Listas, Menus, Layout, Imagens, Ícones, Grafos, Janelas e Núcleo em `light`; as demais em `win98css`/`sproutlands` por amostragem). Achado: na primeira exibição de uma página, `Label` com `wrap` e altura `auto` em coluna Flex ganhava uma linha a mais (a altura era medida com o `w` antigo e só o relayout seguinte corrigia). Correção em `layout/flex.lua` (`buildItems` recebe a largura cruzada e a aplica só durante a medição, restaurando `el.w` depois para o `place` ainda invalidar o item; vale em `apply` e `measure`). 2 testes novos em `testing/test_layout.lua` (533 passando). Lição: gravar `el.w` sem restaurar escondia a mudança do `place` e deixava filhos sem relayout. Limitação: só colunas Flex; Grid e `row` com texto que quebra seguem dependendo da largura anterior.

**Referência da API no README:** `love-gui/README.md` ganhou a seção "Referência da API" (módulo `GUI`, contexto, `Element`, layouts, tabela de todos os widgets com propriedades/métodos/eventos, janelas, teclado, animações, temas e widgets personalizados). Os nomes saíram das anotações LuaCATS e dos `emit` do código; os trechos de exemplo (widget próprio com `Classe:create`, `keyboard:bind/unbind`, `animate`, `silent`) foram executados num projeto externo. Limitações: é um resumo (os detalhes de cada widget continuam em `docs/widgets.md`); `GraphEditor` e `Theme` não têm todos os métodos listados; as seções antigas "Temas" e "Janelas" do README repetem em parte a referência. A referência é escrita à mão, sem verificação automática contra o código.

**Fechamento — documentação, tutorial e exemplos (2026-10-31):** `love-gui/examples/tutorial/` (11 programas completos e conferidos por captura de tela em dark: `ola`, `contador`, `login`, `configuracoes`, `tarefas`, `calculadora`, `painel`, `bloco_de_notas`, `contatos`, `widget_proprio`, `temas_animacao`; `love . tutorial <nome>` no `main.lua`) e `docs/tutorial.md` reescrito do zero (20 capítulos em 4 partes: projeto mínimo, aplicativos, temas/estilos/animação/widget próprio e referência rápida com erros comuns). O código mostrado no tutorial é injetado dos arquivos, e `testing/test_tutorial.lua` (13 testes) monta cada exemplo, simula a entrada e confere que o texto do tutorial é idêntico aos arquivos e que todo trecho lua do tutorial e do README compila. Novos: `docs/getting_started.md`, `docs/faq.md`, `docs/README.md` (índice); atualizados `README.md` (uso, estrutura, comandos), `docs/widgets.md` e `docs/architecture.md` (decisões 32 a 38, pendências reais), `docs/testing.md` (suítes novas e verificação externa) e `CHANGELOG.md`. Verificação em projeto externo: os esqueletos do README, de `getting_started.md` e do tutorial com cada um dos 11 exemplos, todos os temas de `Theme.list()` e o pacote `.love` rodaram sem erro, inclusive com a pasta renomeada (`libs.ui`) e sem `testing/`, `docs/`, `examples/` e pacotes de tema opcionais. Achados nessa passada: o tema `sproutlands` tinha o caminho da fonte fixo em `love-gui/` (corrigido; quebraria com a pasta renomeada) e o exemplo de contatos removia a linha errada quando a tabela estava ordenada (corrigido; o tutorial explica a diferença entre a linha exibida e o índice dos dados). 546 testes passando (`love . --test`). Links relativos e âncoras da documentação conferidos por script (0 quebrados). Limitações: tutorial e exemplos só foram conferidos visualmente no tema dark (o bloco de notas também no light); só o bloco de notas usa `love.filesystem` (arquivo `nota.txt` na pasta de dados).

---

## 16. Encerramento do projeto

**Encerrado em 2026-10-31, versão `0.0.1`.** Este é o balanço final; o documento não será mais atualizado a cada tarefa.

### Resultado

| Item | Estado |
|---|---|
| Fases 0 a 14 (§6) | Concluídas, com os critérios de aceitação verificados (detalhes por fase no §15) |
| MVP (§8) | Concluído: janela arrastável e redimensionável com título, label, campo de texto e botão (`testing/test_integration.lua`) |
| Checklist (§13) | Todos os itens marcados |
| Testes | 546 passando (`love . --test`); benchmark em `love . --bench` |
| Documentação | `love-gui/docs/README.md` (índice), tutorial com 11 programas executáveis, FAQ, referência da API no README |
| Exemplos | Galeria (`love .`), tutorial (`love . tutorial <nome>`), editor de texto (`love . editor`), seletor de cores (`love . picker`), editor de shaders (`love . shader`) |
| Projeto externo | Verificado (pasta renomeada, sem `testing/docs/examples`, empacotado em `.love`) |

### Divergências em relação ao plano

- **Estrutura de arquivos (§3):** não foram criados `core/state.lua`, `core/utils.lua`, `core/scheduler.lua` (sem necessidade; o agendamento ficou em `render/animation.lua`), `render/clipping.lua` (o clipping está em `render/renderer.lua`) e `widgets/canvas.lua` (um widget próprio com `drawSelf` cobre o caso). Os exemplos planejados (`examples/desktop.lua`, `layout.lua`, `menus.lua`, `custom_widget.lua`...) viraram a galeria (`showcase.lua`), os programas de `examples/tutorial/` e os aplicativos de `examples/apps/`. Surgiram módulos não previstos: `core/spatial.lua`, `render/{icons,debug,stats,markup,ninepatch}.lua`, `syntax/`, `meta/`, `assets/`, `third-party/`.
- **Widgets além do plano:** SpinBox, ComboBox, MenuBar, FileDialog, Toast, CodeEditor, LogView, Console, Carousel, Accordion e GraphEditor, mais `overflow`, modelo de caixa, índice espacial, Flex `wrap`, ícones, shaders em imagens e janelas modais.
- **Temas:** `classic`, `dark`, `light`, `win98css` (só código) e `sproutlands`/`cs2d` (pacotes com arte que não é redistribuída; só o manifesto do `sproutlands` é versionado e o `cs2d` é local). Os temas `flat` e `win98` (sprites) foram removidos por licença.

### Antes de distribuir (ações do usuário)

- **Commit e tag:** as mudanças estão no working tree, sem commit (regra 15). O release `0.0.1` precisa de um commit e de uma tag, quando o usuário decidir.
- **Arte de terceiros:** o `sproutlands` (Cup Nooble) não permite redistribuição e só uso não comercial; o `cs2d` (Unreal Software) está fora do repositório (somente local, sem rastreamento). Conferir `CREDITS.md` ao publicar.

### Backlog (não bloqueia a versão 0.0.1)

- **Janelas:** sempre-no-topo, barra de tarefas interna, persistência de geometria, botões da barra de título por teclado, skins de barra ativa/inativa nos temas com sprites.
- **Texto:** pré-edição de IME e clipboard sem teste automatizado, menu de contexto nos campos, autocompletar no `Console`, quebra de linha no `CodeEditor`, filtro enquanto se digita no `ComboBox`.
- **Layout e estilo:** ladrilhamento no 9-patch, herança de estilo pela árvore, `content-box`, colapso de margens, spans em trilhas `auto` do Grid, medição de texto dependente da largura anterior em Grid e `row`, cantos arredondados com clipping (o scissor é retangular).
- **Widgets:** Table sem redimensionar/reordenar colunas, `MenuBar` que não abre com Alt sozinho, seleção por arraste e arrastar-e-soltar, `GraphEditor` sem desfazer/agrupamento/minimapa, `Slider` só horizontal, `Tree`/`Table`/`Scrollbar`/`SpinBox` sem skins no `sproutlands`.
- **Plataforma:** touch e gamepad sem tratamento próprio, alto DPI não testado.
- **Qualidade:** cache de medição de texto e de estilo resolvido (só se um benchmark mostrar gargalo), conferência visual dos exemplos novos nos temas com sprites, anotar `third-party/` e `testing/` para o editor, tipar os painters em `meta/types.lua`, verificação automática da referência de API do README contra o código.

### Como continuar

Novas funcionalidades devem partir de um plano novo (copie a estrutura do §1 se quiser manter as regras de trabalho), registrar decisões em `love-gui/docs/architecture.md`, atualizar `CHANGELOG.md` e `docs/` junto com o código e manter `love . --test` verde (a suíte inclui a conferência do tutorial).
