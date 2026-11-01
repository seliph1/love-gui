# Testing and debugging

## Running the suite

```text
love . --test      # repository root; exit code 0 if everything passes
```

On Windows use `lovec.exe` to see the output in the terminal. The list of suites is in
`testing/init.lua`; each module returns `{ ["test name"] = function() ... end }` and uses
`testing/assertions.lua` (`A.eq`, `A.truthy`, `A.falsy`, `A.errors`).

| Suite | Covers |
|---|---|
| `test_element`, `test_context` | tree, cycles, destruction, geometry, frame cycle |
| `test_input` | hit-testing, hover, click, capture, focus, propagation |
| `test_render`, `test_theme`, `test_ninepatch` | renderer, clipping (including with the real `love.graphics`), themes |
| `test_layout` | absolute, flex, grid, anchors, limits and empty containers |
| `test_widgets`, `test_widgets_adv`, `test_text` | basic and advanced widgets, text editing |
| `test_window` | order, dragging, resizing, states |
| `test_animation`, `test_keyboard` | animations, Tab and shortcuts |
| `test_integration` | windows + widgets + layout + focus + capture combined (public API only) |
| `test_debug` | overlay and debugging utilities |
| `test_box`, `test_overflow` | box model, scrolling (`overflow`) and the spatial index |
| `test_image`, `test_icons`, `test_markup`, `test_stats` | images and shaders, icons, color markup, performance statistics |
| `test_inspector` | the property grid: schema, editors, gestures, defaults/revert, filter, scrubbing |
| `test_toolbar_statusbar`, `test_color_picker`, `test_dialog` | toolbar (toggles, groups, overflow, keyboard), status bar, color picker (and `render/color.lua`) and the confirm/alert/prompt dialogs |
| `test_spinbox`, `test_combobox`, `test_carousel`, `test_accordion`, `test_menubar`, `test_filedialog` | specific widgets |
| `test_code_editor`, `test_console`, `test_graph_editor` | code editor, log/console and graph editor |
| `test_win98css` | the `win98css` theme (includes pixel checks on a real Canvas) |
| `test_apps`, `test_shader_graph` | example apps (`examples/apps/`) |
| `test_tutorial` | the 11 programs in `examples/tutorial/` (built and driven only through events), the equality between the code in `docs/tutorial.md` and the files, and the compilation of every ```lua snippet in the documentation |

`testing/helpers.lua` provides a fake `love.graphics` (`H.newCtx`, `H.click`) for tests that do not need
pixels; the tests marked "real" draw on a Canvas and read the pixels.

### Conventions for integration tests
- Use only input events (`ctx:mousepressed`, `ctx:textinput`, `ctx:keypressed`...) and `ctx:update(0)`.
- Compute click positions from `el:getGlobalBounds()`, not from fixed theme numbers.
- Finish by checking that focus, hover and capture did not get stuck (`ctx.focus.focused`,
  `ctx.input.hovered`, `ctx.input.captured`).

## Debug mode

```lua
gui:setDebug(true)                       -- turns the overlay on (drawn last in gui:draw())
gui:setDebug({ labels = true })          -- options: bounds, clip, info, labels, stats (FPS and GC memory)
gui:setDebug(false)

print(GUI.Debug.dump(gui))               -- tree as text: * focus, > hover, # capture
print(GUI.Debug.describe(el))            -- type:name, local/global position, size, flags
print(GUI.Debug.path(el))                -- root > ... > el
GUI.Debug.effectiveClip(el)              -- x, y, w, h of the inherited clip, or nil
```

In the demo (`love .`), **F12** toggles the overlay. Colors: gray = bounds; yellow = element under the
cursor; orange = that element's effective clipping area; green = keyboard focus; magenta = mouse
capture. The panel in the bottom-left corner shows the mouse position, the element under the cursor
(local and global coordinates, flags), the clip, the path in the tree, the focus and the capture. The
overlay does not change the tree or the application's graphics state.

Limitations: the overlay does not show draw order or cost per element; hidden elements are not
drawn; the panel uses a fixed 12 px font.

## Verification in an external project

The suite runs inside the repository. To check that the library works when copied into another project
(paths, fonts, icons and themes read through `love.filesystem`):

1. Create a folder with `conf.lua` (`t.version = "12.0"`) and a `main.lua` with the skeleton from
   [getting_started.md](getting_started.md), and copy `love-gui/` into it (you may rename it and use
   `require("libs.ui")`; `testing/`, `docs/` and `examples/` may be left out).
2. Run `love .` in the folder and then package it (a ZIP with `main.lua` at the root, extension `.love`)
   and run `love project.love`.
3. For each name in `GUI.Theme.list()`, create `GUI.new({ theme = name })`, a window with a few widgets and
   draw one frame.

This verification was done for version `0.0.1`: the README skeleton, the `getting_started.md` one, the
tutorial's with each of the 11 examples, every available theme and the `.love` package all worked without
errors, including with the folder renamed and without `testing/`, `docs/`, `examples/` and the optional
theme packages.
