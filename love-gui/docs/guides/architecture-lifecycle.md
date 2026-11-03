# Architecture & Lifecycle Guide

This guide details the internal architecture of `love-gui`, explaining how the element tree works, how layout passes and rendering are scheduled, and how the lifecycle of an element operates.

---

## The Four Core Pillars

```
+-------------------------------------------------------------+
|                         GUI.Context                         |
|  - Manages root element tree                                |
|  - WindowManager (Z-order, docking, snapping, workspaces)   |
|  - Input router (mouse, keyboard, gamepad, touch)           |
|  - Theme & Renderer instance                                |
+------------------------------+------------------------------+
                               |
            +------------------+------------------+
            |                                     |
+-----------v-----------+             +-----------v-----------+
|      Layout Pass      |             |      Render Pass      |
| - Dirty flag propagation            | - Scissor clipping stack
| - Content measurement               | - Theme painter dispatch
| - Recursive arrange                 | - Text font fallbacks
+-----------------------+             +-----------------------+
```

1. **Context (`GUI.Context`)**: The master controller. Instantiated once per GUI instance (`gui = GUI.new()`). It holds the root element, coordinates input routing, tracks active/hovered elements, and owns the `WindowManager`.
2. **Element Hierarchy (`GUI.Element`)**: Every visible item—from a window down to an icon or label—is an `Element`. Elements form a strict tree (`parent` and `children`).
3. **Layout Pipeline**: Sizing and positioning are separated from rendering. Changes to text, child counts, or dimensions mark elements dirty (`needsLayout = true`), deferring layout computation to the start of the next frame.
4. **Render Pipeline**: Uses a lightweight `Renderer` that abstracts LÖVE drawing primitives, maintains a transformation and scissor clipping stack, and dispatches to theme painters.

---

## The Lifecycle of a Frame

During each tick of your application loop:

```
love.update(dt)
  │
  ├─ 1. Forward events to gui:update(dt)
  │      ├─ Advance animations & transitions (springs, fades, lerps)
  │      ├─ Check hover timers (tooltips, toasts, double-clicks)
  │      └─ Run element updateSelf(dt) hooks
  │
  └─ 2. Layout Resolution (if dirty)
         ├─ Phase A: Measure content (bottom-up: children report requested sizes)
         └─ Phase B: Arrange bounds (top-down: layout engines distribute w, h, x, y)

love.draw()
  │
  └─ Forward to gui:draw()
         ├─ Scissor clip to root viewport
         ├─ Paint root elements & containers
         ├─ Paint WindowManager layers (backdrops, docked panes, floating windows)
         ├─ Paint overlays (menus, popups, tooltips, toasts, modals)
         └─ Paint debug overlay (if debug mode is active)
```

---

## Dirty Flags & Layout Scheduling

To maintain 60–144+ FPS performance with complex interfaces, `love-gui` never recalculates layout immediately when a property changes. Instead, it utilizes dirty flags:

```lua
element:invalidateLayout()
```

- When you call `element:setText("new text")` or `container:add(child)`, `invalidateLayout()` is invoked.
- This sets `element.needsLayout = true` and propagates upwards through the `parent` chain to the nearest layout root or window.
- On the next `gui:update(dt)`, only the subtrees marked dirty are recomputed.

---

## Coordinate Systems

`love-gui` distinguishes between two coordinate spaces:

1. **Local Coordinates (`lx, ly`)**: Relative to the top-left corner of the element `(0, 0)`.
2. **Global / Screen Coordinates (`gx, gy`)**: Absolute coordinates on the LÖVE display window.

### Conversion Methods

```lua
-- Convert global mouse position to element's local coordinates:
local lx, ly = element:toLocal(screenX, screenY)

-- Convert element's local coordinate to screen space:
local gx, gy = element:toGlobal(0, 0)

-- Get absolute bounding box:
local ax, ay, aw, ah = element:getAbsoluteBounds()
```

---

## Element Lifecycle Methods

When authoring custom widgets or extending `GUI.Widget`, you can implement any of these lifecycle hooks:

```lua
local MyWidget = GUI.Widget:extend("MyWidget")

-- 1. Initialization: called upon instantiation (GUI.MyWidget.new(props))
function MyWidget:create(props)
    local el = GUI.Widget.create(self, props)
    el.customState = 0
    return el
end

-- 2. Sizing: return the requested width and height based on content
function MyWidget:measureSelf(availW, availH)
    return 120, 32
end

-- 3. Layout: arrange internal children when bounds change
function MyWidget:layoutSelf(w, h)
    -- position children within w and h
end

-- 4. Drawing: render custom primitives via the renderer
function MyWidget:drawSelf(renderer)
    local col = self:getStyle("bg") or { 0.2, 0.2, 0.2, 1 }
    renderer:rect(self.x, self.y, self.w, self.h, col, 4)
end

-- 5. Per-frame update: advance custom timers or state
function MyWidget:updateSelf(dt)
    -- called during gui:update(dt)
end

-- 6. Event handling: intercept or process raw inputs
function MyWidget:handleEvent(ev)
    if ev.type == "mousedown" then
        -- handle click
        return true -- consumes event
    end
end

-- 7. Destruction: cleanup resources when element:destroy() is called
function MyWidget:onDestroy()
    -- cleanup canvases, shaders, or custom timers
end
```

---

## The Workspace System

`love-gui` has a built-in **state system** (called "workspace" in the API): the context has one active state, and any element or window can be tied to a state ID. Use it for application screens ("menu", "game", "editor") or virtual desktops.

- The active state is stored only in the context: `gui:setWorkspace(id)` / `gui:getWorkspace()` (default `1`).
- Tag an element or a window with `workspace = id`. While another state is active, it and its children are not drawn, updated, hit-tested or focused:
  ```lua
  local hud = gui:add(GUI.Container.new({ workspace = "game" }))
  local menu = gui:add(GUI.Container.new({ workspace = "menu" }))
  local inventory = gui:createWindow({ title = "Inventory", workspace = "game" })
  gui:setWorkspace("menu") -- hides hud and inventory, shows menu
  ```
- **Defaults:** an element with no `workspace` belongs to every state. `gui:createWindow` tags the window with the state that is active when it is created; use `allWorkspaces = true` for a window that must appear everywhere.
- `allWorkspaces = true` (or `el:setAllWorkspaces(true)`) keeps an element or window in every state regardless of its tag. It only works at the top of a branch: a child inside a container of another state is hidden together with it.
- Elements hidden by a state still take their slot in flex/grid layouts, unlike `visible = false`.
- `nil` cannot be a state ID: `gui:setWorkspace(nil)` selects the default state.

