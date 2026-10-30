# Teclado e acessibilidade (Fase 11)

Código: `accessibility/keyboard.lua` (atalhos e Tab) e `accessibility/navigation.lua` (ordem de foco).
Nenhuma configuração é necessária: basta encaminhar `love.keypressed` para `gui:keypressed`.

## Fluxo de uma tecla

1. `keydown` é despachado ao elemento focado (ou à raiz) e sobe pelos pais.
2. Se alguém chamou `stopPropagation()`/`preventDefault()`, a tecla está consumida e `gui:keypressed` retorna `true`.
3. Senão, a ação padrão roda: primeiro os **atalhos** (`gui.keyboard`), depois **Tab/Shift+Tab**.

Por isso um widget sempre vence um atalho global (ex.: Ctrl+C num campo de texto, Enter num botão),
e um `Menu` aberto, que consome todas as teclas, não deixa o foco escapar.

## Tab / Shift+Tab

- Ordem = ordem da árvore (em profundidade); só entram elementos `focusable`, habilitados e visíveis.
  Desativados e ocultos são ignorados. A navegação é circular.
- `el.tabStop = false` tira o elemento da ordem de Tab (continua focável por clique ou `el:focus()`).
- **Escopo:** o ancestral mais próximo do foco com `focusScope = true` — `Window` já é um escopo, então Tab
  circula dentro da janela. Sem foco, começa pela janela ativa; fora de janelas, vale a raiz.
  Shift+Tab sem foco começa pelo último elemento.
- Ctrl/Alt/Gui+Tab não navegam (ficam para o sistema/aplicação).
- Um widget que quiser Tab para si (ex.: editor que insere tabulação) chama `ev:preventDefault()` em `keydown`.
- API: `GUI.Navigation.order(scope)`, `GUI.Navigation.move(ctx, backwards)`.

## Atalhos

```lua
local id = gui.keyboard:bind("ctrl+shift+n", function(ev) newFile() end)
gui.keyboard:bind("f5", reload, { repeatable = true })
gui.keyboard:bind("delete", removeSelected, { scope = listWidget }) -- só com o foco dentro de listWidget
gui.keyboard:unbind(id)
```

- Formato: modificadores `ctrl`, `shift`, `alt`, `gui` + uma tecla do LÖVE, com `+`. Os modificadores
  precisam coincidir **exatamente** (`ctrl+s` não dispara com Ctrl+Shift+S).
- Callback que retorna `false` deixa a tecla seguir para o próximo atalho (e não a conta como tratada).
- Atalhos disparam uma vez por pressionamento; `repeatable = true` inclui a repetição de tecla.
- `bind`/`unbind` dentro de um callback são seguros.
- Modificadores são lidos de `love.keyboard.isDown` (substituível em testes: `GUI.Keyboard.isDown`).

## Foco visual

- Um contorno de 1px (estilo `focusColor`, padrão `@focus` do tema) é desenhado sobre o elemento
  focado, **só depois de uso do teclado** (`ctx.focus.visible`); um clique de mouse o esconde.
- `focusRing = false` na instância desativa o contorno (padrão em `TextInput`/`TextArea`, que têm cursor).
  Sobrescreva `Element:drawFocusRing(r, x, y)` para um visual próprio.
- O contorno é desenhado dentro do clipping do pai, logo após o `drawSelf` do elemento.

## Navegação interna dos widgets (já existente)

Botões/checkables: Enter/Espaço. Slider: setas/Home/End. List/Tree/Table: setas, Home/End, PageUp/Down, Ctrl/Shift.
Tabs: setas/Home/End. Dropdown: setas, Enter, Alt+Down. ComboBox: Down abre a lista (depois, teclas do Menu). Menu: setas, Enter, Esc, ←/→ em submenus.

## Limitações e dependências externas

- Os botões da barra de título das janelas (fechar/minimizar/maximizar) são só do mouse.
- Sem mnemônicos (`&Arquivo`), sem atalhos exibidos nos menus, sem `tabIndex` numérico.
- Sem integração com leitores de tela (o LÖVE não expõe as APIs de acessibilidade do sistema).
- Atalhos globais do sistema operacional e teclas reservadas pela plataforma não chegam ao LÖVE.
