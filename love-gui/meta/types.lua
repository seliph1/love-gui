---@meta
-- =============================================================================
-- Shared library types (LuaCATS / LuaLS). Never loaded at runtime.
-- Each module's classes are annotated in its own file; only the types used by
-- several of them live here (colors, events, layout props, theme definition...).
-- =============================================================================

---Color `{ r, g, b [, a] }` with components from 0 to 1 (optional alpha, default 1).
---@alias GUI.Color number[]

---Literal color or theme token (`"@name"`, resolved by `colors`/`metrics`).
---@alias GUI.ColorRef GUI.Color|string

---Spacing of a box. Number = all sides; list = `{ left, top, right, bottom }`.
---@class GUI.InsetsTable
---@field left? number
---@field top? number
---@field right? number
---@field bottom? number

---@alias GUI.Insets number|number[]|GUI.InsetsTable

---Rectangle `{ x, y, w, h }`.
---@alias GUI.Rect number[]

---@alias GUI.Align "left"|"center"|"right"

---@alias GUI.Orientation "horizontal"|"vertical"

---Events delivered by `el:on(type, fn)` / `handleEvent`. Input types come from the core;
---the semantic ones (`action`, `change`, ...) are emitted by the widgets and do not bubble (`bubbles = false`).
---Any string is accepted (custom events, via `Widget:emit`).
---@alias GUI.EventType
---| "mousedown" | "mouseup" | "mousemove" | "click" | "contextmenu" | "wheel" | "mouseenter" | "mouseleave"
---| "keydown" | "keyup" | "textinput" | "focus" | "blur"
---| "filedrop" | "directorydrop"
---| "dragstart" | "dragmove" | "dragenter" | "dragover" | "dragleave" | "drop" | "dragend"
---| "action" | "change" | "submit" | "activate" | "toggle" | "select" | "close" | "sort"
---| "scroll" | "statechange" | "outsideclick" | "dismiss" | "deactivate"
---| "tabmove" | "rowmove" | "nodemove" | "iconclick" | "dock" | "undock" | "dockchange"
---| "canvasdown" | "canvasup" | "canvasmove" | "canvaswheel" | "canvaszoom" | "canvaspan"
---| string

---@alias GUI.ContextMenuSpec GUI.MenuItem[]|GUI.Menu|false|fun(el: GUI.Element, x: number, y: number): (GUI.MenuItem[]|GUI.Menu|nil)

---@alias GUI.Listener fun(ev: GUI.Event)

---Options of a child for the parent's layout engine (`el.layoutProps`). See `docs/layouts.md`.
---@class GUI.LayoutProps
---@field width? number|"auto"           # preferred size; "auto" = content size
---@field height? number|"auto"
---@field minW? number
---@field maxW? number
---@field minH? number
---@field maxH? number
---@field margin? GUI.Insets             # Flex/Grid/Anchors (`el.margin` takes precedence)
---@field grow? number                   # Flex: fraction of the free space
---@field shrink? number                 # Flex: default 1
---@field alignSelf? "start"|"center"|"end"|"stretch"  # Flex
---@field col? integer                   # Grid (1-based)
---@field row? integer
---@field colSpan? integer
---@field rowSpan? integer
---@field halign? "stretch"|"start"|"center"|"end"     # Grid
---@field valign? "stretch"|"start"|"center"|"end"     # Grid
---@field anchors? { left?: number, top?: number, right?: number, bottom?: number }  # Anchors

---Instance style properties (`el.style`): direct values or state variants.
---The property vocabulary is open and defined by each widget/theme (`docs/themes.md`).
---@class GUI.StyleTable
---@field bg? GUI.ColorRef
---@field fg? GUI.ColorRef
---@field borderColor? GUI.ColorRef
---@field borderWidth? number
---@field radius? number
---@field padding? number
---@field fontSize? number
---@field fontPath? string
---@field fontFallbacks? string|love.Font|(string|love.Font)[]|false
---@field fallbackFonts? string|love.Font|(string|love.Font)[]|false
---@field hover? GUI.StyleTable
---@field pressed? GUI.StyleTable
---@field checked? GUI.StyleTable
---@field focused? GUI.StyleTable
---@field disabled? GUI.StyleTable
---@field [string] any

---Theme definition (see `render/theme.lua` and `docs/themes.md`).
---@class GUI.ThemeDefinition
---@field name? string
---@field extends? string|GUI.Theme      # base theme (registered name or Theme)
---@field requires? string[]             # required files; if missing, the theme disappears from `Theme.list()`
---@field colors? table<string, GUI.Color>
---@field metrics? table<string, number>
---@field skins? table<string, table>    # sprite packs (see `docs/themes.md`)
---@field styles? table<string, GUI.StyleTable|{ extends?: string }>

---@alias GUI.EasingName
---| "linear"
---| "quadIn"
---| "quadOut"
---| "quadInOut"
---| "cubicOut"
---| "backOut"

---Menu item / dropdown option.
---@class GUI.MenuItem
---@field text? string
---@field shortcut? string               # shortcut text shown on the right
---@field action? fun(item: GUI.MenuItem)
---@field separator? boolean
---@field enabled? boolean               # false = cannot be chosen
---@field checked? boolean
---@field items? GUI.MenuItem[]          # submenu
---@field [string] any                   # custom fields

---`Tree` node.
---@class GUI.TreeNode
---@field text? string
---@field children? GUI.TreeNode[]
---@field expanded? boolean
---@field enabled? boolean
---@field [string] any

---`Table` column.
---@class GUI.TableColumn
---@field title string
---@field key string|integer             # key of the cell in the row
---@field width? number                  # px; without a width it shares the remaining space
---@field align? GUI.Align
---@field sortable? boolean
---@field resizable? boolean             # default true; false disables resizing this column
---@field minWidth? number               # default 40 (only columns without `width`)
---@field format? fun(value: any, row: table): string
---@field headerIcon? string             # icon next to the header title
---@field icon? fun(row: table): string|nil  # icon of each cell in the column
