# Editor integration (LuaLS)

The library is annotated in the [LuaCATS](https://luals.github.io/wiki/annotations/) format and works
with the [Lua Language Server](https://luals.github.io/) (sumneko's **Lua** extension for VSCode, plus
Neovim, Zed, Sublime, JetBrains/EmmyLua and other LSP clients). There is no build step: the editor just
needs to see the `love-gui/` folder in the workspace.

## What you get

- Autocomplete and *hover* with the description, parameters and return of every public method.
- Typed props in the constructors: `GUI.Button.new({ text = "OK", align = "center" })` suggests the
  props (`GUI.ButtonProps`) and flags invalid values (`align = "middle"`, `direction = "diagonal"`).
- Types that follow the chain: `gui:createWindow(...)` returns `GUI.Window`; `win:add(widget)` returns
  the widget's own type; `btn:on("action", function(ev) ... end)` delivers `ev` as `GUI.Event`.
- Navigation (*go to definition*, *find references*) and safe renaming.

## Setup

`require("love-gui")` (the folder's `init.lua`) already returns the `GUI` type. For LÖVE itself, use
LuaLS's *love2d* addon. In your project's `.vscode/settings.json` (or `.luarc.json`):

```json
{
    "Lua.runtime.version": "LuaJIT",
    "Lua.workspace.library": ["${3rd}/love2d/library"]
}
```

If the library folder is not inside the workspace (e.g. installed elsewhere), add it to
`Lua.workspace.library`.

LuaLS's addon describes LÖVE 11.x; the 12.0-only functions the project uses are declared in
`meta/love12.lua`.

## Annotation conventions

| Convention | Example |
|---|---|
| Classes have the `GUI.` prefix | `GUI.Element`, `GUI.Button`, `GUI.Context` |
| Constructor props live in `GUI.<Name>Props` (they inherit `GUI.ElementProps`) | `GUI.SliderProps` |
| The constructor is declared as the class's `new` field | `---@field new fun(props?: GUI.ButtonProps): GUI.Button` |
| Hooks that subclasses may define are optional fields | `drawSelf?`, `measureSelf?`, `handleEvent?` |
| Shared types live in `meta/types.lua` | `GUI.Color`, `GUI.Insets`, `GUI.EventType`, `GUI.LayoutProps` |
| Internal methods/fields start with `_` and are not annotated as API | `_setBounds`, `_set` |

### Custom widget

To get autocomplete on your own widget, declare the class and its props:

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

## Known limitations

- The types of style/theme names (`styleName`, `style` properties) are not enumerated: the vocabulary
  is open (`docs/themes.md`). `GUI.StyleTable` lists only the most common properties.
- `el.layoutEngine`, `el.style` and other instance fields are annotated on `GUI.Element`; a subclass's
  own fields must be declared by it (`---@field`).
- The `third-party/` modules (`input.lua`, `bump.lua`) are not annotated by this library.
- The annotations are not checked by the automated tests: `lua-language-server --check` is the way to
  verify them (the warnings that remain in `testing/` come from calls with simplified values).
