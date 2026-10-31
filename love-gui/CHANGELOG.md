# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). O versionamento
segue [SemVer](https://semver.org/lang/pt-BR/): enquanto a versão for `0.x`, a API pública pode
mudar entre versões menores, e toda mudança incompatível é registrada aqui.

## [0.0.1] - 2026-10-31

Primeira versão (`GUI._VERSION = "0.0.1"`). A API pública ainda pode mudar.

### Adicionado
- Núcleo: contexto, árvore de elementos, ciclo de vida (entrada → update → animações → layout →
  draw), eventos com propagação, foco de teclado e captura do mouse.
- Renderização: renderer com clipping aninhado, texto com cache de fontes, 9-patch, painters.
- Temas: `classic`, `dark`, `light`, `win98css` (só código) e pacotes com sprites `sproutlands` e `cs2d` (a arte não é distribuída e o `cs2d` nem é versionado: o tema só
  aparece em `Theme.list()` se os arquivos estiverem no disco; manifesto com `requires`).
- Layouts: absoluto, Flex (com `wrap`), Grid e âncoras; modelo de caixa (borda, padding, margem);
  `overflow` com rolagem e índice espacial para muitos filhos.
- Widgets: Container, Label, Separator, Button, Checkbox, Radio, Toggle, Image (com shaders),
  ProgressBar, Slider, Tooltip, TextInput, TextArea, CodeEditor, SpinBox, ComboBox, Dropdown, List,
  ListView, Tree, Table, Tabs, Scrollbar, Menu, MenuBar, FileDialog, LogView, Console, Carousel,
  Accordion, GraphEditor.
- Janelas: gerenciador, arraste, redimensionamento, minimizar/maximizar, janelas modais.
- Animações, navegação por teclado (Tab, atalhos), ícones (FatCow, Pixel Food), realce de sintaxe.
- Ferramentas: modo de depuração, estatísticas de desempenho, benchmark (`love . --bench`),
  suíte de testes (`love . --test`), anotações LuaCATS.
- Exemplos: galeria de widgets, editor de texto, seletor de cores, editor de shaders por nós.

### Alterado
- Cor de tema `heading` (títulos da galeria), com fallback para `accent`; o `sproutlands` define uma verde escura e ajusta o estilo `graph` (fonte 14, cabeçalho branco).
- Tema `win98css`: a fonte MS Sans Serif (proprietária) foi substituída pela Roboto.
- O executor de testes fixa `love.keyboard.isDown` em `false`, para que Shift/Ctrl pressionados
  durante a suíte não alterem o resultado dos testes de Tab e atalhos.

### Corrigido
- Flex em coluna: itens esticados na horizontal (como `Label` com `wrap`) eram medidos com a largura antiga na primeira passada e ganhavam altura a mais até o próximo relayout; agora o `apply` e o `measure` medem com a largura final.
- Um `bg` explícito em `el.style` agora vence a skin e o painter do tema no fundo do elemento
  (antes, em temas com sprites, o painel do tema cobria a cor escolhida, p. ex. nos slides do
  Carousel da galeria).

### Removido
- Tema `flat` (sprites `UI_Flat_*`, de origem e licença desconhecidas).
- Tema `win98` com sprites do Godot (substituído por `win98css`).
- Fonte `microsoft_sans_serif.ttf`.
