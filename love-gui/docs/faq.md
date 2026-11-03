# Frequently asked questions

Short answers to common questions and problems. For the step-by-step, see the [tutorial](tutorial.md).

## Appearance and layout

**My widget does not show up.**
Almost always it ended up with size 0. Without `w`/`h`, a widget inside a container with Flex only has a size
if you ask for one: `layoutProps = { height = "auto" }` (measures the content), `layoutProps = { grow = 1 }`
(takes the space that is left) or `h = 28` / `w = 100`. Press **F12** in the gallery (or call
`gui:setDebug(true)`) to see the bounds of every element.

**All the widgets stay in the top-left corner.**
The container has no layout engine. Call `container:setLayout("flex", { direction = "column" })`
(or give each child an `x, y`).

**How do I center a widget?**
In a Flex, use `justify = "center"` (main axis) and `align = "center"` (cross axis) on the container.
For a single child in the center: a Flex container with both values and the child with its own size.
With anchors, no anchor keeps the position; center by computing `x = (parent.w - child.w) / 2`.

**How do I make a row of equal-sized buttons?**
A `row` container with `gap` and each button with `layoutProps = { grow = 1 }`.

**Long text does not wrap / disappears.**
`Label` only wraps with `wrap = true`; in that case also give `layoutProps = { height = "auto" }` so the height
follows the number of lines.

**The screen is high density (HiDPI) and the clipping fails.**
Clipping uses the same drawing units as LÖVE (logical pixels). Scaled screens have not been tested.

## Events and values

**Which event do I use on each widget?**
`Button`: `action`. `Checkbox`/`Radio`/`Toggle`/`Slider`/`SpinBox`: `change` (`ev.value`). `TextInput`: `change`
(on every edit) and `submit` (Enter). `List`/`Tree`/`Table`: `change` and `activate`. Full table in
[events.md](events.md).

**I changed the value from code and `change` fired.**
That is the default behavior. Pass `true` at the end (`slider:setValue(30, true)`, `input:setText("x", true)`) to
update silently.

**How do I read the current value?**
`checkbox.checked`, `slider.value`, `input:getText()`, `dropdown:getValue()`, `list:getSelectedIndex()`,
`table:getSelectedRow()`.

**The button click also acts on my game.**
The GUI's handlers return `true` when it consumed the event: `if gui:mousepressed(x, y, b) then return end`.

**How do I know whether focus is in a text field (so as not to fire game shortcuts)?**
`gui.focus.focused` is the element with keyboard focus, or `nil`. The return value of `gui:keypressed(...)` is also
`true` when the GUI handled the key.

## Windows

**How do I center a window?**
Compute it from the root: `x = (gui.root.w - w) / 2`, `y = (gui.root.h - h) / 2` (see the tutorial's notepad).

**How do I prevent closing the window?**
In the `close` event: `win:on("close", function(ev) ev:preventDefault() end)`.

**How do I make a dialog that blocks the rest?**
`gui:createWindow({ ..., modal = true })`. A dark veil covers the windows behind. Elements added directly to the root
(outside the `WindowManager`) and global shortcuts without `scope` are not blocked.

**How do I show a window only once (without duplicating)?**
Keep the reference and test `if win and not win:isDestroyed() then win:activate() return end`.

## Text

**Backspace and the arrows do not repeat when I hold the key.**
`love.keyboard.setKeyRepeat(true)` is missing in `love.load`.

**Does it work with accents and emoji?**
The text is UTF-8 and the caret/Backspace work per character (code point). Emoji with modifiers and combining
accents count as several characters. Bidirectional text is not supported. IME pre-edit (Japanese,
Chinese…) depends on LÖVE/the system and has not been tested.

**Can I use another font?**
Yes: in the style (`style = { fontPath = "fonts/mine.ttf", fontSize = 16 }`) or in the theme (the `default` property).
Fonts are shared in a cache: never create a font per frame. Include the accents in the font if your
text uses them.

**Does love-gui support font fallbacks (e.g. CJK, Japanese, Chinese, symbols)?**
Yes! LÖVE supports font fallbacks via `Font:setFallbacks`. You can configure fallbacks:
- Globally: `GUI.setFontFallbacks("path/to/cjk.ttc")`
- Per context: `GUI.new({ fontFallbacks = { "path/to/cjk.ttc" } })` or `gui:setFontFallbacks(...)`
- Per renderer: `r:setFontFallbacks(...)` or `r:getFont(14, nil, { "path/to/cjk.ttc" })`
- Per widget/style: `style = { fontFallbacks = { "path/to/cjk.ttc" } }`
Fallback fonts are loaded at the matching font size, shared in the cache, and applied transparently to text measuring, layouts, and rendering.

## Themes and styles

**How do I switch the theme?**
`gui:setTheme("light")`. The available list is in `GUI.Theme.list()`.

**I changed `style = { bg = ... }` and the button lost its theme look.**
In themes with sprites, an explicit `bg` beats the skin and the button is drawn with a flat color. To only adjust the
color across the whole app, create a derived theme (`extends`); use `style = { bg = ... }` when you really want a
flat background on that widget.

**The `cs2d` theme does not show up.**
That package depends on art that is not distributed with the library. Without the files on disk, the theme disappears
from `Theme.list()`; `GUI.Theme.find("cs2d")` explains which files are missing.

**How do I create a dark theme with another accent?**
`GUI.registerTheme("mine", { extends = "dark", colors = { accent = { 0.9, 0.4, 0.1 } } })`. See chapter 12 of the tutorial.

## Animation

**The `x`/`y` animation "snaps back".**
A layout engine (Flex/Grid) repositions the children on every layout. Animate inside an `"absolute"`
container, or animate `opacity` and colors.

**How do I stop an animation?**
`local t = el:animate(...)`; then `t:cancel()` (stops where it is) or `t:finish()` (goes to the end and calls `onComplete`).

## Performance

**My list has 100 thousand items. Is it slow?**
`List`, `Tree` and `Table` are virtualized: only the visible rows are drawn, so the cost does not depend on the
size. A `Container` with `overflow` and thousands of **widgets** as children uses a spatial index from 64
children on. See [performance.md](performance.md) for the numbers and `love . --bench` to measure on your
computer.

**My app allocates a lot of memory.**
Turn on the statistics panel (`gui:setDebug(true)`; first line of the panel) to see FPS, ms per frame and KB
allocated per second. Avoid creating tables inside `drawSelf`/`updateSelf`.

## Project

**Can I rename the `love-gui` folder?**
Yes; only the `require` changes (`require("libs.ui")`). See [getting_started.md](getting_started.md).

**Can the API change?**
While the version is `0.x`, yes. Every incompatible change is recorded in `CHANGELOG.md`.

**How do I run the tests?**
`love . --test` at the repository root (`lovec.exe` on Windows, to see the output). See [testing.md](testing.md).

**How do I contribute?**
Read the archived project plan, [archive/AGENTS.md](../../archive/AGENTS.md) (work rules, decisions and progress log;
in Portuguese), record decisions in [architecture.md](architecture.md) and run the suite (`love . --test`) before
sending changes.
