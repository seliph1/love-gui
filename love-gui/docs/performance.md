# Performance

## Benchmark

```
love . --bench              # all scenarios
love . --bench grid         # only the scenarios whose name contains "grid"
```

(On Windows, use `lovec.exe` to see the output in the terminal.) The code is in
`testing/benchmark.lua`; for a new scenario, add a function to `scenes` and an entry to
`Bench.scenes`.

For each scenario, the time (ms) and the allocated memory (KB, with the GC stopped during measurement)
are measured, as averages per call:

| Column | What it measures |
|---|---|
| setup | building the tree + the first `update` (includes the first layout) |
| layout | **full** relayout (all elements marked dirty) |
| idle | `ctx:layout()` with nothing dirty (should be ~0) |
| update | `ctx:update(dt)` of a frame with no changes |
| hit | `ctx:hitTest(x, y)` at the screen center |
| draw | `ctx:draw()` on a Canvas, with the real `love.graphics` |

The numbers depend on the machine, the driver and the theme: always compare before/after **on the same
machine**. `draw` includes the cost of LÖVE's graphics calls, which dominates the result.

### Scenarios

`flat_widgets` (hundreds to thousands of widgets in Flex, with clipping), `deep_nesting` (40 levels
of nested Flex), `grid` (500 to 8000 cells), `big_list` (100 thousand items) and `big_table`
(50 thousand rows) — these two virtualized —, `windows` (10 overlapping windows) and `markdown` (10 KB and 51 KB
documents with headings, lists, code and tables).

### Reference results

LuaJIT 2.1, LÖVE 12 (nightly), `dark` theme, 960×600 window:

| Scenario | Elements | layout | update | hit | draw |
|---|---:|---:|---:|---:|---:|
| flat_widgets (150 rows) | 602 | 0.32 ms | 0.03 ms | 0.001 ms | 6.2 ms |
| flat_widgets (1000 rows) | 4002 | 2.2 ms | 0.22 ms | 0.006 ms | 4.4 ms |
| deep_nesting (40) | 83 | 0.07 ms | 0.005 ms | 0.001 ms | 1.0 ms |
| grid (2000) | 2002 | 1.1 ms | 0.12 ms | 0.03 ms | 8.1 ms |
| grid (8000) | 8002 | 5.1 ms | 0.47 ms | 0.09 ms | 8.3 ms |
| big_list (100 thousand) | 3 | 0.02 ms | 0.001 ms | 0.0001 ms | 0.20 ms |
| big_table (50 thousand) | 3 | 0.02 ms | 0.001 ms | 0.0001 ms | 0.50 ms |
| windows (10) | 202 | 0.09 ms | 0.007 ms | 0.0003 ms | 1.3 ms |
| markdown (~10 KB) | 3 | 1.8 ms | 0.002 ms | 0.0001 ms | 0.14 ms |
| markdown (~51 KB) | 3 | 8.9 ms | 0.003 ms | 0.0003 ms | 0.12 ms |

Conclusions from the measurements:

- `idle` is ~0: without invalidation, layout costs nothing.
- Virtualized lists and tables cost the same with 100 items or 100 thousand (only the visible rows are
  drawn).
- `draw` stays almost constant between 1000 and 4000 widgets because clipping discards what is outside
  the visible area (`Renderer:isVisible`); the cost follows the number of **visible** elements.
- A full relayout allocates ~0.5 KB per element (the engines' helper tables). It is rare (only when
  something is invalidated) and has not been optimized.

## Scrollable container with many children (spatial index)

Scenario `scroll_panel`: a `Container` with `overflow = "auto"`, N freely positioned buttons, scrolled to
the middle. Model: ts2d (loveframes' `scrollpanel`) indexes the children in a spatial hash; here the
index is our own (`core/spatial.lua`), rebuilt on every layout and queried with the visible area.
Measured on the same machine (`love . --bench scroll_panel`), without the index → with the index (128 px
cells):

| Children | hit-test | draw | full layout | update |
|---|---|---|---|---|
| 5,000 | 0.064 → 0.005 ms | 3.85 → 4.03 ms | 0.27 → 0.82 ms | 0.46 → 0.75 ms |
| 20,000 | 0.270 → 0.005 ms | 5.03 → 3.88 ms | 1.37 → 5.29 ms | 1.98 → 3.67 ms |
| 50,000 | 1.02 → 0.005 ms | 7.98 → 3.88 ms | 5.30 → 16.4 ms | 5.59 → 8.32 ms |

Hit-testing and drawing cost the same with any number of children (the rest of the draw is the cost of
the ~280 visible buttons). The price is the relayout: rebuilding the index costs ~0.3 µs per child and
only happens when the layout changes (resizing, adding, moving), never when scrolling. `update` still
visits all the children (the run-to-run noise is large). The index is only created with at least
`Container.indexThreshold` (64) children and `overflow` active. For thousands of *uniform* items,
`List`/`Tree`/`Table` (data virtualization) are still cheaper, since they do not create one element per
item.

## Optimizations done (with measurements)

| Measured problem | Fix | Before → after |
|---|---|---|
| Grid layout with **quadratic** cost: each item without a fixed position re-examined the grid from row 1, and each track's offset was summed from the first one | `place` keeps the occupied cells per row and the first row with a vacancy; the track offsets are accumulated once | 2000 cells: 28.7 → 1.1 ms; 8000 cells: 453 → 5.1 ms |
| `Style.resolve` allocated a states table for each property read (6 to 8 times per button per frame) | states table reused in the internal paths (the public `Style.states` still returns a new table) | allocation per frame in `draw` (150 rows): 470 KB → 0.5 KB; `draw` ~15% faster |

The Grid got regression tests (`testing/test_layout.lua`): hole-filling by items without a position and
reading order across 1000 cells.

## Good practices for library users

- Prefer `List`/`Table`/`Tree` (virtualized) to thousands of widgets in a `ListView`.
- Use `clipChildren = true` on scrollable areas: drawing and hit-testing discard what is outside.
- Avoid changing `x/y/w/h` (or calling `setText` etc.) every frame without need: each change invalidates
  the layout of the parent and the ancestors. Changes with the same value are ignored.
- Fonts are shared by size/file in the renderer's cache; do not create fonts per widget.

## Known limitations and pending items

- `Style.resolve` still walks the theme chain per property; there is no resolved-style cache per
  element (no bottleneck was measured).
- Text measurement (`Label:measureSelf`) is not cached; it is only redone on relayout.
- `draw` walks the whole tree; off-screen subtrees are avoided only through `clipChildren`.
- There is no benchmark for a very long `TextArea` or a `Tree` with many nodes.

## Long text fields

`love . --bench text` measures `TextInput`/`TextArea` with 13 thousand and 200 thousand characters (cursor
at the end, focus active). Fixes guided by measurement: (1) `TextInput` prints only the visible span of
long lines (`visibleSlice`); (2) `InputField` memoizes `utf8.len` and `font:getWidth` by content (emptied in
`updateWrap`); (3) `_sync` starts from the previous frame's scrollbar state — before, restarting without
bars changed the width twice per frame and redid the line wrapping of the whole text. Drawing per frame:
TextInput 13 thousand chars 7.2→0.15 ms; 200 thousand 108→0.24 ms; TextArea 13 thousand 5.3→0.3 ms.
Limitation: selecting a whole very long line still measures the selected text every frame (~2 ms with 13
thousand chars).

## Markdown viewer

Scenario `markdown` (`love . --bench markdown`): documents of 20 and 100 sections (~10 KB and ~51 KB) with
headings, styled paragraphs, lists, a quote, a Lua code block and a table. What the first version cost and
what changed (51 KB document, same machine):

| Step | First version | Now | What changed |
|---|---:|---:|---|
| Layout (text, width or theme change) | 353 ms | 8.9 ms | `TextBatch`es are built on first draw (and dropped when offscreen) instead of at layout; word widths are cached per font; items are plain tables drawn by shared functions (no closure per item); a single layout pass when the scrollbar guess is right |
| Window resize (width) | 337 ms | ~9 ms | same as above |
| Resize in height only | 337 ms | ~0 ms | no re-layout unless the scrollbar appears or disappears |
| Draw (warm frame) | 0.2–5 ms | ~0.15 ms | vertical bands find the visible items without scanning the document |
| Scrolling through the whole document | — | ~1 ms/frame | batches are created for lines that come into view and released afterwards (at most ~600 live) |

Text is positioned on whole pixels everywhere, including inside the batches: fractional offsets blur glyphs.
