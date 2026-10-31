# Animations

`render/animation.lua` interpolates numeric fields and colors over time, driven by `dt`
(`ctx:update(dt)` advances everything). An animation never changes a widget's logic: it only writes
values into fields of the target.

```lua
el:animate({ opacity = 0, x = 200 }, { duration = 0.3, easing = "quadOut", delay = 0,
    onComplete = function(target) end })
ctx:animate(anyTable, { v = 10 })   -- the target does not have to be an Element
```

It returns a `Tween` with `:cancel()`, `:finish()` and `:isActive()`.

| Option | Default | Notes |
|---|---|---|
| `duration` | `0.25` | seconds; `0` applies on the next update |
| `easing` | `"quadOut"` | `linear`, `quadIn`, `quadOut`, `quadInOut`, `cubicOut`, `backOut` or a function `f(t)` |
| `delay` | `0` | seconds before starting |
| `onComplete` | — | runs once, only on natural completion or `:finish()` |

## Rules

- **Properties:** numbers and colors (`{r, g, b [, a]}`, per component). Colors are written into a new
  table on the target; shared tables (the theme's) are never mutated.
- **Geometry:** on Elements, `x/y` use `setPosition` and `w/h` use `setSize` (they invalidate the
  layout). If a layout repositions the element, it wins over the animation on the next frame; animate
  elements outside automatic layout (or the container's preferred size).
- **Opacity:** `el.opacity` (0..1, default 1) multiplies the alpha of the element and its descendants
  (`Renderer.alpha`). `opacity = 0` skips drawing the subtree (it still receives events; use
  `visible`/`enabled` for that).
- **Conflicts:** animating a property that is already being animated on the same target replaces only
  that property.
- **Cancellation:** `:cancel()` keeps the current value, without `onComplete`. Destroying the element
  (or the context) cancels its animations silently — there are no orphaned tasks.
- **Frame order:** input → element `update` → animations → layout → draw.

## Limitations

No sequences/parallelism (use `onComplete`), no animation of theme style properties (animate a color
of the element itself) and no automatic transitions in the built-in widgets.
