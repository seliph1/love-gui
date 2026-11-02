# Themes and styles

Code: `render/theme.lua` (format, registry, inheritance), `render/style.lua` (resolution for an element), `themes/{classic,dark,light}.lua`. 9-patch: `render/ninepatch.lua`.

## Using

```lua
local gui = GUI.new({ theme = "dark" })   -- name, definition (table) or Theme; default: "dark"
gui:setTheme("light")                      -- switches at runtime
GUI.registerTheme("mine", { extends = "dark", colors = { accent = { 1, 0.5, 0 } } })
```

`setTheme` relays out the whole tree and calls `el:onThemeChanged(theme)` on each element that defines it (use it to drop caches that depend on the theme).

A widget gets values like this, without knowing the theme:

```lua
local Button = GUI.Element:extend()
Button.styleName = "button"                -- which `styles` entry to use (default: "default")

function Button:drawSelf(r, x, y)
    local radius = self:getStyle("radius", 0)           -- getStyle(prop, fallback)
    r:rect(x, y, self.w, self.h, self:getStyle("bg"), radius)
    r:printIn(self.label, x, y, self.w, self.h, "center", self:getStyle("fg"), GUI.Style.font(self, r))
end
```

The states come from the element's flags (`pressed`, `checked` — set by the widget), from the context's focus and hover, and from `enabled` (inherited from the ancestors).

## Theme format

```lua
return {
    name = "dark",
    extends = "classic",                    -- optional; registered name or Theme
    colors  = { surface = { 0.18, 0.19, 0.22 }, text = { 0.9, 0.9, 0.9 }, ... },
    metrics = { fontSize = 14, padding = 6, radius = 3, ... },
    styles  = {
        default = { bg = "@surface", fg = "@text", disabled = { fg = "@textDisabled" } },
        button  = { bg = "@button", hover = { bg = "@buttonHover" }, pressed = { bg = "@buttonPressed" } },
    },
}
```

- **Tokens:** a `"@name"` value becomes `colors.name` (or, if absent, `metrics.name`). A nonexistent token raises an error. That is why `dark`/`light` only redefine `colors`/`metrics` and inherit all of `classic`'s `styles`.
- **Properties** are open (`bg`, `fg`, `borderColor`, `borderWidth`, `radius`, `padding`, `fontSize`, `fontPath`, ...). `false` is a valid value (e.g. `label.bg = false`); `nil` means "not defined, look at the next level".
- Reserved **states**, from highest to lowest priority: `disabled`, `pressed`, `checked`, `focused`, `hover`. They are sub-tables of the style.
- **Theme inheritance:** `extends` deep-merges (tables) on top of the parent theme; colors are values and are replaced whole. The parent is never changed; cycles raise an error.
- **Style inheritance:** `extends = "other"` inside a style; without it, it inherits from `default`.

## Precedence (highest → lowest)

For the property `p` of an element, with active states `E`:

1. `el.style[state][p]` for each state in `E` (explicit instance variant)
2. `el.style[p]` (explicit instance value)
3. Theme, style `el.styleName`: for each style in the chain (itself → its `extends` → `default`): state variants from `E`, then the base value. **The more specific style beats the more general one, even against a state variant of the general one.**
4. `fallback` passed to `getStyle`

A consequence of (2) coming before (3): an explicit `el.style.bg` applies in every state, including hover. To change only one state, use `el.style = { hover = { bg = ... } }`.

The same rule applies to the **kind of drawing** of the background: an explicit `bg` on the instance (`el.style.bg`, including `false`, or the `bg` of the variant of an active state) beats the theme's skin and painter (`paint`), and the element is drawn with the style's color and border (`Style.hasOwnBackground`). If the instance also defines `skin` or `paint`, those apply again. Without this, a deliberately colored `Container` would show up with the theme's panel in themes with sprites.

There is no inheritance through the element tree yet (a child does not inherit the parent's `fg`): each element resolves through its own `styleName`.

## Styles of the default theme

`default`, `panel`, `label`, `button`, `input`, `window`, `titlebar`. Every other widget adds its own entry to `classic.lua` (using tokens) and the other themes inherit it.

## 9-patch (`render/ninepatch.lua`)

See also the full guide in [ninepatch.md](ninepatch.md).

```lua
local np = GUI.NinePatch.new(image, { 4, 4, 4, 4 })      -- left, top, right, bottom (image px); or a number
local np = GUI.NinePatch.new(atlas, 3, { region = { 32, 0, 32, 32 } })
r:ninePatch(np, x, y, w, h, color)                         -- or np:draw(x, y, w, h)
```

Corners keep a fixed size; edges and center are stretched. A margin of 0 omits the corresponding cells (3-part bars and dividers). A destination smaller than the margins shrinks them proportionally. For pixel art, `image:setFilter("nearest")` and integer positions. Tiling: `NinePatch.new(image, 4, { tile = true })` repeats the centre at its original size (the last repetition is cut off) instead of stretching it, and `tile = "all"` repeats the edges too, along their long axis; corners never change. Each tiled cell is copied once, on first use, into a small `repeat`-wrapped canvas, so a tiled area costs one draw call (not one per repetition). In a skin spec it is a field: `{ image = ..., region = ..., margins = 6, tile = true }`.

## Painters: themes that draw themselves (`win98`)

Besides colors, metrics and image skins, a style can carry **painters**: functions that draw a part of the widget in place of the default drawing. The widget only asks the theme (`Style.paint`); all the logic of how the theme is drawn lives in its folder. That is how `win98` is made, with no textures: 1–2 px bevels in four system colors, like the CSS recreations (98.css).

```lua
-- themes/my_theme.lua
styles = {
    button = { paint = function(el, r, x, y, w, h, st, info)
        r:rect(x, y, w, h, el:getStyle("bg"))
        -- ...draws the frame; st.pressed / st.hover / st.focused / st.disabled / st.checked
    end, borderWidth = 2 },
}
```

Signature: `fn(el, r, x, y, w, h, st, info)`. `st` is a reused table with the element's flags (only valid during the call); `info` is optional, passed by the widget (active tab, expanded node...). Colors and measures still come from `el:getStyle(...)`, so a derived theme changes the look by swapping colors. Painters inherit and accept state variants like any property. Without a painter, the skin applies and then the default drawing. `borderWidth` reports the width of the frame the painter draws (it is what `Style.inset` and the text fields use to inset the content).

| Property | Part drawn | Who calls it |
|---|---|---|
| `paint` | the element's background (replaces skin, `bg` and border) | `Style.drawBackground` (all background widgets) and Separator |
| `borderPaint` | only the frame, redrawn over the children | `Style.drawBorder` (ListView) |
| `indicatorPaint` | the whole indicator (box, radio, track + knob) | Checkbox, Radio, Toggle |
| `arrowPaint` | arrow button; node arrow (`info.expanded`) | Dropdown, ComboBox, Tree |
| `trackPaint`, `thumbPaint`, `fillPaint` | track, thumb and fill | Slider (`trackPaintV`, `thumbPaintV`, `fillPaintV`), ProgressBar (`fillPaint`, `fillPaintV`, `paintV`) |
| `trackPaint`, `decPaint`, `incPaint`, `thumbPaint` | track, arrow buttons and thumb | Scrollbar |
| `spinPaint` | the two stacked buttons | SpinBox |
| `bodyPaint`, `tabPaint` | body and each tab (`info`: `active`, `hover`, `index`, `minX`, `maxX`) | Tabs |
| `headerPaint` | each title (`info`: `index`, `sorted`) | Table |
| `glyphPaint` | title bar button icon (`el.kind`) | window buttons |
| `focusPaint` | focus indicator (`fn(el, r, x, y, w, h)`) | any focused element |

Generic props (valid in any theme): `pressedOffset` (the button's text moves down N px when pressed) and `disabledShadow` (shadow color of disabled text, Windows-style emboss).

**The `win98` folder** (`themes/win98/`): `theme.lua` (the `bevelHi/Light/Shadow/Dark` colors, active and inactive title bar gradients, styles wired to the painters), `draw.lua` (bevels, track checkerboard, indicators, arrows) and `pixmaps.lua` (pixel art: mark, radio, window icons, arrows). The inactive window uses the gray gradient (the `titlebar` style's base state) and the active one the blue (`checked`). Only the neutral primitives live in the `Renderer`: `r:bitmap(x, y, rows, palette)`, `r:gradient(x, y, w, h, c1, c2)` (cached mesh) and `r:dotRect(...)`.

Limitations: the font is Roboto (`assets/fonts/Roboto-Regular.ttf`, 12 px; only the regular weight exists, so the title's bold is simulated by drawing the text twice; it replaced MS Sans Serif, which is proprietary); no hover on buttons (like Windows 98); menus and the menu bar are flat; the spin and dropdown arrows are a single drawing.

## Theme packages with sprites (skins)

A package is a folder at `themes/<name>/` with a `theme.lua` manifest (a regular theme, normally `extends = "classic"`) and the assets. The built-in themes are discovered in the `themes/` folder (file `themes/<name>.lua` or package `themes/<name>/theme.lua`): just create the folder, no list registration. `GUI.Theme.list()` returns the available names (built-in and registered) in alphabetical order, useful for a theme picker. Built-ins with sprites: `cs2d` (translucent, rounded gray windows; CS2D's BMPs) and `sproutlands` (Sprout Lands pack: panels and buttons in sandy tones, light fields). The art of both **is not redistributed** (their licenses do not allow it): the repository versions only `sproutlands`'s `theme.lua`; the whole `themes/cs2d/` folder (including its `theme.lua`) is ignored by git, exists only locally and was removed from the history (`.gitignore`, `CREDITS.md`). The manifest declares `requires = { "path/to/file", ... }`; if any file is missing, the theme disappears from `Theme.list()` and `Theme.find` raises an error saying which are missing (`Theme.missingFiles(def)`). Use it like any theme: `GUI.new({ theme = "sproutlands" })`.

The manifest is the only part specific to each package. It translates the art's own organization into the common vocabulary, with a `skins` table:

```lua
local root = (...):gsub("%.theme$", ""):gsub("%.", "/")   -- "love-gui/themes/sproutlands"
return {
    extends = "classic",
    skins = {
        button = {                                            -- skins[name][state]
            normal  = { image = root .. "/textures/button_normal.png", margins = 3 },
            hover   = { image = root .. "/textures/button_hover.png",  margins = 3 },
            focused = { image = ..., margins = { 3, 3, 4, 4 } },
            -- region = { x, y, w, h } crops a sprite inside an atlas / ignores transparency
        },
    },
    styles = { button = { skin = "button" } },               -- the style points to the skin
}
```

- The skin state uses the same vocabulary and the same priority as styles; without a skin for the state, `normal` applies. `theme:getSkin(name, states)` returns a `NinePatch` (images are loaded once and stored in the theme; `theme:clearSkinCache()` discards them; `Theme.loadImage` is the loader, with `nearest` filtering).
- Widgets do not know about skins: they call `Style.drawBackground(el, r, x, y[, w, h])`, which draws the style's skin (property `skin`) or, without one, `bg`/border/`radius`. A theme without art keeps working and the precedence on this page applies to `skin` too.
- Atlases: skins with `region` from the same image share the texture (the theme stores images by path). `sproutlands` crops everything from `Sprite sheet for Basic Pack.png` (and the window from `Setting menu.png`) with `rect(x, y, w, h, margins)`; the coordinates were extracted by connected components of the image and checked against magnified grids.
- Image and font paths (`fontPath` in `styles.default`) are written in the manifest from `root`, with no loader magic.
- Filling in a new skin is just adding entries to the manifest; no widget code changes.
- Compound state: `disabledChecked` (disabled + checked) is its own skin key, consulted before the normal priority (without it, `disabled` beats `checked`).
- Part skins: besides `skin`, some widgets read style properties that name extra skins, via `Style.drawSkin` (stretched) and `Style.drawIcon` (original size, centered). Without the property, the widget draws with colors as before.

| Style | Properties |
|---|---|
| `toggle` | `skin` (states `normal`, `checked`; track and knob are part of the image; the height is `indicatorSize` and the width follows the image's aspect ratio) |
| `checkbox`, `radio` | `skin` (states `normal`, `checked`, `disabled`, `disabledChecked`; the mark may be part of the image), `indicatorSize`; `markSkin` (checkbox: icon drawn on top when checked, with or without the box's `skin`), `markCircle` (radio: with a skin, draws a `mark` circle on top when checked) |
| `slider` | `trackSkin`, `thumbSkin` (+ `thumbWidth`/`thumbHeight`), `fillSkin` + `fillInset` (fill over the track); vertical orientation supports `trackSkinV`, `thumbSkinV` (+ `thumbWidthV`/`thumbHeightV`), `fillSkinV` + `fillInsetV`, `trackWidth` |
| `progress` | `skin` (background), `fillSkin`, `fillInset` (fill inset), `fillTile` (tiles the image instead of stretching), `indicatorSize`; vertical orientation supports `skinV`, `fillSkinV`, `fillInsetV`, `fillTileV`, `indicatorSizeV` |
| `scrollbar` | `parts = { vertical = {...}, horizontal = {...} }` with `track`, `thumb`, `dec`, `inc` (skin names) |
| `dropdown` | `skin`, `arrowSkin` (arrow button, original size) |
| `tree` | `arrowSkin` (expanded), `arrowCollapsedSkin` |
| `tabs` | `bodySkin` (body), `tabSkin` (tabs; the active one extends 2 px over the body) |
| `menu`, `list` | `skin` |
| `spinbox` | `skin` (field, inherited from `input`), `spinSkin` (the two stacked buttons, original size), `spinWidth`, `spinInset`; `spinSplit = true` puts one button at each end (`spinDecSkin` on the left, `spinIncSkin` on the right; use `padding` ≥ `spinWidth + spinInset`) |
| `textarea` | style of `TextArea` (inherits from `input` in classic; may have its own `skin`) |
| `titlebar` | `skin` (states `normal`/`checked` = active), `height`, `padding`; floating bar: `floatOffset` (px the banner sticks out above the window; normal state only) and `floatMinWidth` — the banner is centered, with the title's width, and the buttons sit loose in the top-right corner; the window stops clipping its children (the content clips itself) and `moveToGlobal` keeps the banner visible |
| `button` | `glowSkin` (+ `glowColor`, `glowAlpha`, `glowSpeed`): gradient drawn over the background, with an opacity `glow` (0..1) that rises and falls gradually with hover (`glowSpeed` = units per second; `glowSkin = false` turns it off, as in `dropdown` and `titlebarButton`) |
| `dropdown` (text) | `arrowText`, `arrowTextOpen`: arrow glyph when there is no `arrowSkin` (e.g. `"+"` / `"-"`) |
| `titlebarButton` | `closeSkin`, `minimizeSkin`, `maximizeSkin`, `restoreSkin` (the whole button, original size; states `normal`/`hover`/`pressed`) |
| `tabs` (per tab) | `tabActiveSkin`, `tabHoverSkin`: replace `tabSkin` for the active / hovered tab |

The `template` package (`themes/template/`) is an art-free starting point for an original style: `layout.lua` lists every cell of one sprite sheet, `SPEC.md` is the brief for painting it (see its `README.md`).

Mask: a skin with `mask = true` treats the image as a mask, with luminance becoming alpha and the RGB kept (grayscale art on black, with no alpha channel; this is the case of `cs2d`'s `.bmp` files). `Theme.loadImage(path, mask)` receives the flag; the masked texture is stored separately from the normal one. `cs2d` uses `gui_shade.bmp` (gradient) as `glowSkin` and an icon from `gui_icons.bmp` (16x16 grid, via `region`) as the close button and as the checkbox mark; a translucent/rounded window is just `bg` with alpha and `radius` in the `window` style (the content still clips as a rectangle, hence `padding`).

Current limits: the 9-patch stretches unless the skin sets `tile` (the progress bar's `fillTile` is separate); content margins (`content_margin_*`) are not modeled (use `padding` in the style); sprites with no matching widget go unused (`hslider_tick`, `vslider_slider`, `vslider_grabber`, `vslider_tick`: there are no slider ticks or vertical slider); `sproutlands` maps button, input, panel, window, tabs, checkbox, radio, toggle, slider, progress, dropdown (arrow), list, menu and the close button (no scrollbar, tree or spinbox: there is no equivalent art, they keep the theme's colors); in the slider and the progress bar the fill is a color (`fill`), because the pack only has a 2 px fill; assigning the 3 button columns to the normal, hover and pressed states is a guess based on appearance; the pack's font only has uppercase letters without accents, so the theme uses Jersey 10 (OFL, `assets/fonts`).
