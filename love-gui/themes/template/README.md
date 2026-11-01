# `template` theme

A skeleton for an original pixel-art style: one sprite sheet where every UI element has its own cell.

| File | What it is |
|---|---|
| `layout.lua` | **Source of truth** for every cell (skin, state, x, y, w, h, 9-patch margins). |
| `sheet.png` | The sprite sheet. As shipped: a flat grey wireframe, so the theme already works. |
| `guide.png` | The sheet at 4x with cell bounds, margins and labels. Hand this to the artist. |
| `SPEC.md` | The art brief (rules, 9-patch explanation, cell tables, palette to return). Fill in its "Style brief" table first. |
| `theme.lua` | Builds the skins from `layout.lua` and wires them to the widget styles. |
| `gen/` | LÖVE script that writes `sheet.png`, `guide.png` and `SPEC.md` from `layout.lua`. |

## Handing it to an artist (or an agent)

Give them `SPEC.md`, `guide.png` and `sheet.png`. They repaint `sheet.png` in place, cell by cell, and return it with
the palette as hex. Then set the `colors` in `theme.lua` from that palette.

## Regenerating

After editing `layout.lua` (moving or adding a cell), from the repository root:

```text
love love-gui/themes/template/gen            # wireframe sheet + guide + spec
love love-gui/themes/template/gen --blank    # same, but sheet.png fully transparent
love love-gui/themes/template/gen --keep-sheet   # only guide.png and SPEC.md (use once the art is painted)
```

LÖVE's PNG encoder picks the smallest format by itself, so a freshly generated `sheet.png` may come out as *indexed*
(palette) instead of RGBA, which breaks pasting art with other colours into it. After regenerating, convert it back
(GIMP: Image > Mode > RGB, then Layer > Transparency > Add Alpha Channel; or
`python -c "from PIL import Image; Image.open('sheet.png').convert('RGBA').save('sheet.png')"`).

**This overwrites `sheet.png`**: do not regenerate after the art has been painted unless the layout changed, and then
move the painted cells by hand. Keep the cell sizes stable once art exists.

To start another style, copy the folder, change `name` and the `root` suffix pattern in `theme.lua`, and regenerate.
