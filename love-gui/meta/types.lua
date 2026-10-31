---@meta
-- =============================================================================
-- Tipos compartilhados da biblioteca (LuaCATS / LuaLS). Nunca é carregado em runtime.
-- As classes de cada módulo ficam anotadas no próprio arquivo; aqui ficam só os
-- tipos usados por vários deles (cores, eventos, props de layout, definição de tema...).
-- =============================================================================

---Cor `{ r, g, b [, a] }` com componentes de 0 a 1 (alfa opcional, padrão 1).
---@alias GUI.Color number[]

---Cor literal ou token do tema (`"@nome"`, resolvido por `colors`/`metrics`).
---@alias GUI.ColorRef GUI.Color|string

---Folgas de uma caixa. Número = todos os lados; lista = `{ left, top, right, bottom }`.
---@class GUI.InsetsTable
---@field left? number
---@field top? number
---@field right? number
---@field bottom? number

---@alias GUI.Insets number|number[]|GUI.InsetsTable

---Retângulo `{ x, y, w, h }`.
---@alias GUI.Rect number[]

---@alias GUI.Align "left"|"center"|"right"

---Eventos entregues por `el:on(tipo, fn)` / `handleEvent`. Tipos de entrada vêm do núcleo;
---os semânticos (`action`, `change`, ...) são emitidos pelos widgets e não sobem (`bubbles = false`).
---Qualquer string é aceita (eventos próprios, via `Widget:emit`).
---@alias GUI.EventType
---| "mousedown" | "mouseup" | "mousemove" | "click" | "wheel" | "mouseenter" | "mouseleave"
---| "keydown" | "keyup" | "textinput" | "focus" | "blur"
---| "action" | "change" | "submit" | "activate" | "toggle" | "select" | "close" | "sort"
---| "scroll" | "statechange" | "outsideclick" | "dismiss" | "deactivate"
---| string

---@alias GUI.Listener fun(ev: GUI.Event)

---Opções de um filho para o engine de layout do pai (`el.layoutProps`). Veja `docs/layouts.md`.
---@class GUI.LayoutProps
---@field width? number|"auto"           # tamanho preferido; "auto" = medida do conteúdo
---@field height? number|"auto"
---@field minW? number
---@field maxW? number
---@field minH? number
---@field maxH? number
---@field margin? GUI.Insets             # Flex/Grid/Anchors (`el.margin` tem precedência)
---@field grow? number                   # Flex: fração do espaço livre
---@field shrink? number                 # Flex: padrão 1
---@field alignSelf? "start"|"center"|"end"|"stretch"  # Flex
---@field col? integer                   # Grid (1-based)
---@field row? integer
---@field colSpan? integer
---@field rowSpan? integer
---@field halign? "stretch"|"start"|"center"|"end"     # Grid
---@field valign? "stretch"|"start"|"center"|"end"     # Grid
---@field anchors? { left?: number, top?: number, right?: number, bottom?: number }  # Anchors

---Propriedades de estilo da instância (`el.style`): valores diretos ou variantes de estado.
---O vocabulário de propriedades é livre e definido por cada widget/tema (`docs/themes.md`).
---@class GUI.StyleTable
---@field bg? GUI.ColorRef
---@field fg? GUI.ColorRef
---@field borderColor? GUI.ColorRef
---@field borderWidth? number
---@field radius? number
---@field padding? number
---@field fontSize? number
---@field fontPath? string
---@field hover? GUI.StyleTable
---@field pressed? GUI.StyleTable
---@field checked? GUI.StyleTable
---@field focused? GUI.StyleTable
---@field disabled? GUI.StyleTable
---@field [string] any

---Definição de tema (ver `render/theme.lua` e `docs/themes.md`).
---@class GUI.ThemeDefinition
---@field name? string
---@field extends? string|GUI.Theme      # tema base (nome registrado ou Theme)
---@field requires? string[]          # arquivos obrigatórios; se faltarem, o tema some de `Theme.list()`
---@field colors? table<string, GUI.Color>
---@field metrics? table<string, number>
---@field skins? table<string, table>      # pacotes com sprites (ver `docs/themes.md`)
---@field styles? table<string, GUI.StyleTable|{ extends?: string }>

---@alias GUI.EasingName
---| "linear"
---| "quadIn"
---| "quadOut"
---| "quadInOut"
---| "cubicOut"
---| "backOut"

---Item de menu / opção de dropdown.
---@class GUI.MenuItem
---@field text? string
---@field shortcut? string               # texto do atalho exibido à direita
---@field action? fun(item: GUI.MenuItem)
---@field separator? boolean
---@field enabled? boolean               # false = não pode ser escolhido
---@field checked? boolean
---@field items? GUI.MenuItem[]          # submenu
---@field [string] any                   # campos próprios

---Nó de `Tree`.
---@class GUI.TreeNode
---@field text? string
---@field children? GUI.TreeNode[]
---@field expanded? boolean
---@field enabled? boolean
---@field [string] any

---Coluna de `Table`.
---@class GUI.TableColumn
---@field title string
---@field key string|integer             # chave da célula na linha
---@field width? number                  # px; sem largura divide o espaço restante
---@field align? GUI.Align
---@field sortable? boolean
---@field minWidth? number               # padrão 40 (só colunas sem `width`)
---@field format? fun(value: any, row: table): string
---@field headerIcon? string                # ícone ao lado do título do cabeçalho
---@field icon? fun(row: table): string|nil  # ícone de cada célula da coluna
