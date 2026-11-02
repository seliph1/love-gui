# Art brief: pixel-art UI sprite sheet

This is the brief for painting the **`sheet.png`** of the `template` theme of love-gui (a Lua GUI library for
LÖVE). The library already knows where every element lives on the sheet; **the job is to paint inside the
cells, nothing else.** Open `guide.png` (same sheet at 4x, with every cell labelled, its bounds in magenta and
its 9-patch margins in cyan) next to `sheet.png` while working.

## Style brief (filled in by whoever requests the art)

| | |
|---|---|
| Mood / genre | _TODO: e.g. cozy farm sim, sci-fi terminal, dungeon crawler_ |
| Palette | _TODO: 8-16 colours as hex, or "free choice, max N colours"_ |
| Outline | _TODO: e.g. 1 px dark outline on everything / selective outline / none_ |
| Light source | _TODO: e.g. top-left, so raised parts are lighter on top/left_ |
| Shapes | _TODO: square / 1 px rounded corners / chamfered_ |
| References | _TODO: links or images_ |

Everything must be **original art**: do not trace, recolour or copy a commercial or licensed UI pack. The point of
this theme is to be free of third-party sprites.

## Hard rules

1. **PNG, RGBA, exactly the size of the current `sheet.png` (512x896 px).** Do not resize, crop or move anything.
2. **Paint only inside the cells.** The coordinates in the tables below are exact (`x, y` = top-left, `w x h` =
   size, in pixels, origin at the top-left of the sheet). The bands between cells (titles, labels) and the cell
   gaps stay fully transparent.
3. **Pixel art, 1:1.** No anti-aliasing, no blur, no half-transparent edge pixels (unless that is the style), no
   scaling or rotation of a drawing. The engine draws sprites with nearest-neighbour filtering.
4. **Every pixel of a cell is yours:** a cell that is not fully opaque is allowed (rounded corners, flat tool
   buttons), but then the transparent pixels must be deliberate.
5. **Keep the states of one skin consistent:** same silhouette, same size; only colours/shading/offset change.
   `normal` is the reference; `hover` slightly lighter/brighter; `pressed` darker or shifted down; `disabled`
   desaturated and low contrast; `focused` has a clearly visible highlight (the keyboard-focus indication);
   `checked` is the "on" look.
6. **Legible at 1x.** A user will see this at real size (no zoom): details smaller than a pixel group do not exist.
7. **Text sits on top.** Anything text is drawn over (buttons, fields, tabs, menus, bars) must keep its centre
   calm and contrasted against the text colours chosen in the palette (see "Palette" below).

## How the 9-patch cells work

Most cells are *stretched* to the size of the widget. A cell with margins `l t r b` is cut by four lines:

```
 <- l ->|                 |<- r ->
 +------+-----------------+------+  ---
 |corner|   top edge      |corner|   t
 +------+-----------------+------+  ---
 | left |     centre      | right|
 | edge |   (stretched)   | edge |
 +------+-----------------+------+  ---
 |corner|   bottom edge   |corner|   b
 +------+-----------------+------+  ---
```

* **Corners** (margin x margin) are drawn as-is. Put all non-repeating detail here.
* **Edges** are stretched along one axis, the **centre** along both: they must look right when stretched, so
  keep them to flat colours, simple gradients (hard-stepped) or 1 px lines. No unique detail.
* Cells marked **repeats** in the `fill` column are *tiled* instead of stretched: the centre (and, for
  "centre + edges", the edges along their long side) is repeated at its original size, with the last copy cut
  off. Those areas must **join seamlessly** left-right and top-bottom (texture, dither, brick, scanlines...).
* Margin `none` means the cell is **not** stretched on that side (fixed-size icons such as checkboxes and arrows).
* The cyan lines in `guide.png` are those cut lines. The margins are part of the design: if a drawing cannot be
  cut at the proposed margin, say so and propose another instead of drawing past the line.

## Palette to hand back

The widgets that have **no sprite** (see below) and all text are coloured by theme tokens in `theme.lua`
(`colors = {...}`). Hand back the finished palette as hex so they can be set to match the art:

`window`, `surface` (panel colour), `surfaceAlt` (field colour), `text`, `textDim`, `textDisabled`, `border`,
`borderDim`, `accent` (selection / progress / links), `accentText` (text on the accent), `focus`, `selection`,
`button`, `buttonHover`, `buttonPressed`.

## Cells

Rows run top to bottom as on the sheet. `margins` are in pixels.

### Button

**Used by:** Button, Dropdown (body), and every widget that inherits the `button` style.

Raised, interactive look. `pressed` is drawn 1 px lower by the theme (pressedOffset), so keep the content centred.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `button` | `normal` | 8 | 30 | 24 | 24 | 6 | stretches |
| `button` | `hover` | 44 | 30 | 24 | 24 | 6 | stretches |
| `button` | `pressed` | 80 | 30 | 24 | 24 | 6 | stretches |
| `button` | `disabled` | 116 | 30 | 24 | 24 | 6 | stretches |
| `button` | `focused` | 152 | 30 | 24 | 24 | 6 | stretches |

### Tool button

**Used by:** Toolbar buttons (toggle buttons use `checked`).

Usually flat: `normal` may be fully transparent so the toolbar shows through; hover/pressed/checked add the frame.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `toolbutton` | `normal` | 8 | 84 | 24 | 24 | 5 | stretches |
| `toolbutton` | `hover` | 44 | 84 | 24 | 24 | 5 | stretches |
| `toolbutton` | `pressed` | 80 | 84 | 24 | 24 | 5 | stretches |
| `toolbutton` | `checked` | 116 | 84 | 24 | 24 | 5 | stretches |
| `toolbutton` | `disabled` | 152 | 84 | 24 | 24 | 5 | stretches |
| `toolbutton` | `focused` | 188 | 84 | 24 | 24 | 5 | stretches |

### Text field

**Used by:** TextInput, TextArea, CodeEditor, ComboBox, SpinBox, and the frame of List / Tree / Table / Log / Markdown.

Sunken look. The inside must stay calm (flat light or dark): text is drawn on top of it.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `input` | `normal` | 8 | 138 | 32 | 24 | 6 | stretches |
| `input` | `focused` | 46 | 138 | 32 | 24 | 6 | stretches |
| `input` | `disabled` | 84 | 138 | 32 | 24 | 6 | stretches |

### Surfaces

**Used by:** panel: Container/Panel. popup: Menu, dropdown list, context menu. tooltip: Tooltip. toast: Toast. window: window body.

Neutral backgrounds that hold other widgets: avoid strong texture near the centre, content is placed over it.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `panel` | `normal` | 8 | 192 | 32 | 32 | 8 | repeats (centre) |
| `popup` | `normal` | 46 | 192 | 32 | 32 | 6 | repeats (centre) |
| `tooltip` | `normal` | 84 | 192 | 24 | 24 | 4 | stretches |
| `toast` | `normal` | 120 | 192 | 32 | 24 | 6 | stretches |
| `window` | `normal` | 158 | 192 | 48 | 48 | 8 | repeats (centre) |

### Bars

**Used by:** toolbar: Toolbar. statusbar: StatusBar. menubar: MenuBar. titlebar: window title bar (`checked` = active window).

Bars are wider than the cell: the centre and edges REPEAT (tile) across the whole bar, so they must join seamlessly.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `toolbar` | `normal` | 8 | 270 | 32 | 32 | 4 | repeats (centre + edges) |
| `statusbar` | `normal` | 46 | 270 | 32 | 24 | 4 | repeats (centre + edges) |
| `menubar` | `normal` | 84 | 270 | 32 | 24 | 4 | repeats (centre + edges) |
| `titlebar` | `normal` | 122 | 270 | 48 | 24 | 6 | repeats (centre + edges) |
| `titlebar` | `checked` | 176 | 270 | 48 | 24 | 6 | repeats (centre + edges) |

### Window buttons

**Used by:** Title bar buttons, drawn at their original size (no stretching).

Each image includes its own background AND its icon. Window buttons are 16 x 14 px.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `close` | `normal` | 8 | 332 | 16 | 14 | none | stretches |
| `close` | `hover` | 44 | 332 | 16 | 14 | none | stretches |
| `close` | `pressed` | 80 | 332 | 16 | 14 | none | stretches |
| `minimize` | `normal` | 116 | 332 | 16 | 14 | none | stretches |
| `minimize` | `hover` | 152 | 332 | 16 | 14 | none | stretches |
| `minimize` | `pressed` | 188 | 332 | 16 | 14 | none | stretches |
| `maximize` | `normal` | 224 | 332 | 16 | 14 | none | stretches |
| `maximize` | `hover` | 260 | 332 | 16 | 14 | none | stretches |
| `maximize` | `pressed` | 296 | 332 | 16 | 14 | none | stretches |
| `restore` | `normal` | 332 | 332 | 16 | 14 | none | stretches |
| `restore` | `hover` | 368 | 332 | 16 | 14 | none | stretches |
| `restore` | `pressed` | 404 | 332 | 16 | 14 | none | stretches |

### Tabs

**Used by:** Tabs: each tab header and the body below. The active tab is stretched 2 px down so it joins the body.

`tabActive` must blend into `tabBody`'s top edge (no bottom border). Bottom margin is 0: the tab opens into the body.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `tab` | `normal` | 8 | 376 | 32 | 22 | l6 t6 r6 b3 | stretches |
| `tabHover` | `normal` | 46 | 376 | 32 | 22 | l6 t6 r6 b3 | stretches |
| `tabActive` | `normal` | 84 | 376 | 32 | 24 | l6 t6 r6 b0 | stretches |
| `tabBody` | `normal` | 122 | 376 | 32 | 32 | 6 | repeats (centre) |

### Checkbox

**Used by:** Checkbox, drawn 16 x 16 at its original size.

The tick is part of the `checked` images (and of `disabledChecked`). `normal`/`hover`/`disabled` are the empty box.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `checkbox` | `normal` | 8 | 438 | 16 | 16 | none | stretches |
| `checkbox` | `hover` | 44 | 438 | 16 | 16 | none | stretches |
| `checkbox` | `checked` | 80 | 438 | 16 | 16 | none | stretches |
| `checkbox` | `disabled` | 116 | 438 | 16 | 16 | none | stretches |
| `checkbox` | `disabledChecked` | 152 | 438 | 16 | 16 | none | stretches |

### Radio

**Used by:** Radio, 16 x 16.

Same states as the checkbox; the dot is part of the checked images.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `radio` | `normal` | 8 | 484 | 16 | 16 | none | stretches |
| `radio` | `hover` | 44 | 484 | 16 | 16 | none | stretches |
| `radio` | `checked` | 80 | 484 | 16 | 16 | none | stretches |
| `radio` | `disabled` | 116 | 484 | 16 | 16 | none | stretches |
| `radio` | `disabledChecked` | 152 | 484 | 16 | 16 | none | stretches |

### Toggle (switch)

**Used by:** Toggle, 32 x 16. Width follows this aspect ratio, so the height is fixed at 16.

Track AND knob are in the image: `normal` = off (knob left), `checked` = on (knob right).

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `toggle` | `normal` | 8 | 530 | 32 | 16 | none | stretches |
| `toggle` | `hover` | 46 | 530 | 32 | 16 | none | stretches |
| `toggle` | `checked` | 84 | 530 | 32 | 16 | none | stretches |
| `toggle` | `disabled` | 122 | 530 | 32 | 16 | none | stretches |
| `toggle` | `disabledChecked` | 160 | 530 | 32 | 16 | none | stretches |

### Slider (horizontal)

**Used by:** Slider (horizontal): track, the filled part, and the handle.

Track and fill are 8 x 8 and stretch horizontally. Shading runs top-to-bottom. The handle is drawn at 16 x 16.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `sliderTrack` | `normal` | 8 | 576 | 8 | 8 | 3 | stretches |
| `sliderTrack` | `disabled` | 44 | 576 | 8 | 8 | 3 | stretches |
| `sliderFill` | `normal` | 80 | 576 | 8 | 8 | 3 | stretches |
| `sliderFill` | `disabled` | 116 | 576 | 8 | 8 | 3 | stretches |
| `sliderThumb` | `normal` | 152 | 576 | 16 | 16 | none | stretches |
| `sliderThumb` | `hover` | 188 | 576 | 16 | 16 | none | stretches |
| `sliderThumb` | `pressed` | 224 | 576 | 16 | 16 | none | stretches |
| `sliderThumb` | `disabled` | 260 | 576 | 16 | 16 | none | stretches |

### Slider (vertical)

**Used by:** Slider (vertical): track, the filled part, and the handle.

Track and fill are 8 x 8 and stretch vertically. Shading runs left-to-right across the 8 px width. The handle is drawn at 16 x 16.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `sliderVTrack` | `normal` | 8 | 622 | 8 | 8 | 3 | stretches |
| `sliderVTrack` | `disabled` | 44 | 622 | 8 | 8 | 3 | stretches |
| `sliderVFill` | `normal` | 80 | 622 | 8 | 8 | 3 | stretches |
| `sliderVFill` | `disabled` | 116 | 622 | 8 | 8 | 3 | stretches |
| `sliderVThumb` | `normal` | 152 | 622 | 16 | 16 | none | stretches |
| `sliderVThumb` | `hover` | 188 | 622 | 16 | 16 | none | stretches |
| `sliderVThumb` | `pressed` | 224 | 622 | 16 | 16 | none | stretches |
| `sliderVThumb` | `disabled` | 260 | 622 | 16 | 16 | none | stretches |

### Progress bar (horizontal)

**Used by:** ProgressBar (horizontal): the trough and the fill (inset 2 px inside the trough).

The fill stretches horizontally; keep its left and right ends inside the 2 px margins.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `progress` | `normal` | 8 | 668 | 24 | 14 | 4 | stretches |
| `progress` | `disabled` | 44 | 668 | 24 | 14 | 4 | stretches |
| `progressFill` | `normal` | 80 | 668 | 8 | 10 | 2 | stretches |
| `progressFill` | `disabled` | 116 | 668 | 8 | 10 | 2 | stretches |

### Progress bar (vertical)

**Used by:** ProgressBar (vertical): the trough and the fill (inset 2 px inside the trough).

The fill stretches vertically; keep its top and bottom ends inside the 2 px margins.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `progressV` | `normal` | 8 | 712 | 14 | 24 | 4 | stretches |
| `progressV` | `disabled` | 44 | 712 | 14 | 24 | 4 | stretches |
| `progressVFill` | `normal` | 80 | 712 | 10 | 8 | 2 | stretches |
| `progressVFill` | `disabled` | 116 | 712 | 10 | 8 | 2 | stretches |

### Arrows and spinner

**Used by:** dropdownArrow: arrow button of Dropdown/ComboBox. spin: the two stacked SpinBox buttons (up above, down below). treeOpen/treeClosed: Tree node arrows.

Drawn at original size on top of the field: include the button background if you want one. The `spin` cell is 14 x 22: upper half = up, lower half = down.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `dropdownArrow` | `normal` | 8 | 766 | 16 | 16 | none | stretches |
| `dropdownArrow` | `hover` | 44 | 766 | 16 | 16 | none | stretches |
| `dropdownArrow` | `pressed` | 80 | 766 | 16 | 16 | none | stretches |
| `dropdownArrow` | `disabled` | 116 | 766 | 16 | 16 | none | stretches |
| `spin` | `normal` | 152 | 766 | 14 | 22 | none | stretches |
| `spin` | `hover` | 188 | 766 | 14 | 22 | none | stretches |
| `spin` | `pressed` | 224 | 766 | 14 | 22 | none | stretches |
| `spin` | `disabled` | 260 | 766 | 14 | 22 | none | stretches |
| `treeOpen` | `normal` | 296 | 766 | 12 | 12 | none | stretches |
| `treeClosed` | `normal` | 332 | 766 | 12 | 12 | none | stretches |

### Scrollbar, vertical

**Used by:** Scrollbar (vertical). One image per part, no states. The bar is 16 px wide.

The track repeats along its length (tile) and the thumb stretches (margins top/bottom only). Thumb min length is its two margins. The arrow buttons are 16 x 16.

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `scrollVTrack` | `normal` | 8 | 818 | 16 | 16 | l0 t4 r0 b4 | repeats (centre + edges) |
| `scrollVThumb` | `normal` | 44 | 818 | 16 | 16 | l0 t5 r0 b5 | stretches |
| `scrollVDec` | `normal` | 80 | 818 | 16 | 16 | none | stretches |
| `scrollVInc` | `normal` | 116 | 818 | 16 | 16 | none | stretches |

### Scrollbar, horizontal

**Used by:** Scrollbar (horizontal). Same as the vertical one, rotated.

The track repeats along its length (tile) and the thumb stretches (margins left/right only).

| skin | state | x | y | w | h | margins | fill |
|---|---|---|---|---|---|---|---|
| `scrollHTrack` | `normal` | 8 | 864 | 16 | 16 | l4 t0 r4 b0 | repeats (centre + edges) |
| `scrollHThumb` | `normal` | 44 | 864 | 16 | 16 | l5 t0 r5 b0 | stretches |
| `scrollHDec` | `normal` | 80 | 864 | 16 | 16 | none | stretches |
| `scrollHInc` | `normal` | 116 | 864 | 16 | 16 | none | stretches |

## Widgets without sprites

These do not read any cell. They are drawn with flat colours taken from the palette tokens above, so they will
follow the art once the palette is set: Inspector, ColorPicker, Accordion, Breadcrumb, Stepper, Dial, Carousel,
GraphEditor, Separator, dock splitters, the focus ring around other widgets, list/menu row selection, table
headers, text selection, tab close buttons, and the minimise/maximise glyph when no window-button cells are used.
Scrollbars only support one image per part (no hover/pressed variants).

## Acceptance checklist

- [ ] Same dimensions as the original sheet; nothing painted outside a cell.
- [ ] Every cell is filled; every state of every skin is present and consistent.
- [ ] 9-patch cells survive being stretched (try 3x the size in an image editor with nearest-neighbour).
- [ ] Palette handed back as hex for the tokens listed above.
- [ ] Checked/on states are obvious without relying on colour alone (shape or position changes too).
- [ ] No third-party art was used as a base.
