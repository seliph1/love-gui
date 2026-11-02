# love-gui documentation

Index of all the documentation. If it is your first time, follow the **Learn** track.

## Learn

| Document | What for |
|---|---|
| [getting_started.md](getting_started.md) | Installing the library, a minimal project, running the examples and distributing |
| [tutorial.md](tutorial.md) | Complete tutorial: from the counter to the notepad, with 11 ready programs in `examples/tutorial/` |
| [faq.md](faq.md) | Frequently asked questions and solutions to common problems |

## Use the library

| Document | Content |
|---|---|
| [widgets.md](widgets.md) | Catalog of all the widgets, windows, icons, text and editing |
| [layouts.md](layouts.md) | Flex, Grid, anchors, box model, scrolling (`overflow`) |
| [events.md](events.md) | Registering events, propagation, each widget's events |
| [themes.md](themes.md) | Themes, styles, precedence, painters, 9-patch and packages with sprites |
| [ninepatch.md](ninepatch.md) | 9-patch reference, margins, cell layout and tiling guide |
| [keyboard.md](keyboard.md) | Focus, Tab, shortcuts and keyboard navigation |
| [animation.md](animation.md) | Animations and transitions |
| [syntax.md](syntax.md) | `CodeEditor` syntax highlighting and creating lexers |
| [editor.md](editor.md) | Autocomplete and types in VSCode (LuaCATS annotations) |

The summarized reference of the public API (the `GUI` module, the context, `Element`, the widget table) is in
the [library README](../README.md#api-reference).

## Understand and contribute

| Document | Content |
|---|---|
| [architecture.md](architecture.md) | Numbered design decisions and pending items |
| [testing.md](testing.md) | Running the suite, writing tests, debug mode |
| [performance.md](performance.md) | Benchmark, reference results and optimizations |
| [../CHANGELOG.md](../CHANGELOG.md) | Version history |
| [../CREDITS.md](../CREDITS.md) | Third-party fonts, icons, libraries and art |
| [../../archive/AGENTS.md](../../archive/AGENTS.md) | Archived project plan, work rules and progress log (in Portuguese) |

## Runnable examples

At the repository root:

```text
love .                      gallery of all the widgets
love . tutorial <name>      tutorial examples (examples/tutorial/)
love . editor               text editor (examples/apps/text_editor.lua)
love . picker               color picker (examples/apps/color_picker.lua)
love . shader               node-based shader editor (examples/apps/shader_editor.lua)
love . builder              visual UI builder (examples/apps/ui_builder.lua)
love . --test               test suite
love . --bench              benchmark
```
