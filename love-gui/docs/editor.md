# Integração com o editor (LuaLS)

A biblioteca é anotada no formato [LuaCATS](https://luals.github.io/wiki/annotations/) e funciona
com o [Lua Language Server](https://luals.github.io/) (extensão **Lua** de sumneko no VSCode,
além de Neovim, Zed, Sublime, JetBrains/EmmyLua e outros clientes LSP). Não há nenhuma etapa de
build: basta o editor enxergar a pasta `love-gui/` no workspace.

## O que você ganha

- Autocompletar e *hover* com descrição, parâmetros e retorno de todos os métodos públicos.
- Props tipadas nos construtores: `GUI.Button.new({ text = "OK", align = "center" })` sugere as
  props (`GUI.ButtonProps`) e acusa valores inválidos (`align = "middle"`, `direction = "diagonal"`).
- Tipos que acompanham a cadeia: `gui:createWindow(...)` devolve `GUI.Window`;
  `win:add(widget)` devolve o tipo do próprio widget; `btn:on("action", function(ev) ... end)`
  entrega `ev` como `GUI.Event`.
- Navegação (*go to definition*, *find references*) e renomeação segura.

## Configuração

`require("love-gui")` (o `init.lua` da pasta) já devolve o tipo `GUI`. Para o LÖVE em si, use o
addon *love2d* do LuaLS. No `.vscode/settings.json` (ou `.luarc.json`) do seu projeto:

```json
{
    "Lua.runtime.version": "LuaJIT",
    "Lua.workspace.library": ["${3rd}/love2d/library"]
}
```

Se a pasta da biblioteca não ficar dentro do workspace (ex.: instalada em outro lugar), adicione-a
a `Lua.workspace.library`.

O addon do LuaLS descreve o LÖVE 11.x; as funções exclusivas do 12.0 usadas pelo projeto estão
declaradas em `meta/love12.lua`.

## Convenções das anotações

| Convenção | Exemplo |
|---|---|
| Classes têm o prefixo `GUI.` | `GUI.Element`, `GUI.Button`, `GUI.Context` |
| Props do construtor ficam em `GUI.<Nome>Props` (herdam `GUI.ElementProps`) | `GUI.SliderProps` |
| O construtor é declarado como campo `new` da classe | `---@field new fun(props?: GUI.ButtonProps): GUI.Button` |
| Hooks que subclasses podem definir são campos opcionais | `drawSelf?`, `measureSelf?`, `handleEvent?` |
| Tipos compartilhados ficam em `meta/types.lua` | `GUI.Color`, `GUI.Insets`, `GUI.EventType`, `GUI.LayoutProps` |
| Métodos/campos internos começam com `_` e não são anotados como API | `_setBounds`, `_set` |

### Widget personalizado

Para ter autocompletar no seu próprio widget, declare a classe e as props:

```lua
---@class MyMeterProps : GUI.ElementProps
---@field value? number

---@class MyMeter : GUI.Widget
---@field new fun(props?: MyMeterProps): MyMeter
---@field value number
local MyMeter = GUI.Widget:extend()
MyMeter.styleName = "progress"

function MyMeter:create(props)
    local el = GUI.Widget.create(self, props)
    el.value = el.value or 0
    return el
end

---@param r GUI.Renderer
---@param x number
---@param y number
function MyMeter:drawSelf(r, x, y)
    r:rect(x, y, self.w * self.value, self.h, self:getStyle("fill"))
end
```

## Limitações conhecidas

- Os tipos dos nomes de estilo/tema (`styleName`, propriedades de `style`) não são enumerados: o
  vocabulário é livre (`docs/themes.md`). `GUI.StyleTable` lista só as propriedades mais comuns.
- `el.layoutEngine`, `el.style` e demais campos de instância são anotados em `GUI.Element`; campos
  próprios de uma subclasse precisam ser declarados por ela (`---@field`).
- Os módulos `third-party/` (`input.lua`, `bump.lua`) não são anotados por esta biblioteca.
- As anotações não são verificadas pelos testes automatizados: `lua-language-server --check` é a
  forma de conferir (os avisos que restam em `testing/` vêm de chamadas com valores simplificados).
