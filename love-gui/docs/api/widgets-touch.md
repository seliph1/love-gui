# Touch Control Widgets

On-screen controls for mobile games: virtual joysticks, a d-pad, action buttons, aimed abilities, a steering wheel, a free-look pad, throttle sliders and a hold-and-drag radial menu. They follow the finger by its touch id, so several controls can be used at the same time (left thumb on the stick, right thumb on the buttons).

- [Common behavior](#common-behavior)
- [`GUI.TouchControls`](#guitouchcontrols) — Overlay that anchors the controls to the screen corners
- [`GUI.Joystick`](#guijoystick) — Fixed or floating analog stick
- [`GUI.TouchButton`](#guitouchbutton) — Round action button with cooldown
- [`GUI.ButtonCluster`](#guibuttoncluster) — Diamond of up to four buttons
- [`GUI.TouchPad`](#guitouchpad) — Free-look / aim area
- [`GUI.TouchSlider`](#guitouchslider) — Large throttle-style slider
- [`GUI.RadialButton`](#guiradialbutton) — Button that opens a radial menu while held
- [`GUI.DPad`](#guidpad) — Directional cross with 4 or 8 directions
- [`GUI.AimButton`](#guiaimbutton) — Ability button aimed by dragging
- [`GUI.SteeringWheel`](#guisteeringwheel) — Steering wheel that springs back
- [Look and icons](#look-and-icons)
- [Putting it together](#putting-it-together)

---

## Common behavior

Every control extends `GUI.TouchControl`:

- **Multi-touch.** Each control follows one pointer at a time (a second finger that lands on it is ignored); different controls take different fingers at once.
- **Touch and mouse.** The controls react to `love.touch*` and to the left mouse button (captured while held), so you can try them on a desktop. Mouse events that LÖVE synthesizes from a finger (`istouch = true`) are ignored, so a finger is never counted twice.
- **They own their touches.** A handled touch does not bubble (a scrolling parent does not steal the drag) and never moves keyboard focus.
- **Cancel.** `control:cancel()`, disabling or hiding a control that is being held releases the finger as if it had lifted (`cancelled = true` in `release`-style events, and vectors go back to zero).
- **Look.** Neutral translucent white, independent of the theme; override per instance with `style = { ... }` (the keys are listed per widget). Disabled controls are drawn faded. See [Look and icons](#look-and-icons).
- Forward the LÖVE touch callbacks, or use `gui:attach()`:

```lua
function love.touchpressed(...) gui:touchpressed(...) end
function love.touchmoved(...) gui:touchmoved(...) end
function love.touchreleased(...) gui:touchreleased(...) end
```

| Method | Description |
|---|---|
| `isActive()` | `true` while a finger (or the mouse) is held on the control. |
| `getPointer()` | Id of the pointer being tracked (touch id, or `"mouse"`), or `nil`. |
| `cancel()` | Lets go of the pointer, as if it was released. |

---

## `GUI.TouchControls`

Transparent overlay that holds the controls. It always fills its parent, keeps the controls anchored to the corners as the window resizes, keeps them inside the device's safe area (notch, rounded corners) and fades or hides them all at once. The overlay itself takes no touches: the rest of the screen still goes to the game and to the GUI underneath.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `margin` | `number` | `24` | Distance from the screen edges used by `place`. |
| `safeArea` | `boolean` | `true` | Keep the controls inside `love.window.getSafeArea()`. |
| `safeInsets` | `table` | `nil` | `{ left, top, right, bottom }` in px, used instead of the system safe area. |
| `opacity` | `number` | `1` | Opacity of the whole overlay (0..1). |
| `fill` | `boolean` | `true` | Follow the size of the parent. |

### Methods

| Method | Signature | Description |
|---|---|---|
| `place(child, corner, ox?, oy?)` | `("bottomleft"\|"bottomright"\|"topleft"\|"topright")` | Adds `child` anchored `ox`/`oy` (default `margin`) from the two edges of that corner. Returns `child`. |
| `show()` / `hide()` / `toggle()` | `()` | `hide()` also lets go of any finger held on a control. |
| `setOpacity(o)` | `(o: number)` | Fades the whole overlay (clamped to 0..1). |
| `refreshSafeArea()` | `()` | Recomputes the safe-area padding (call it after changing `safeInsets`). |

For any other placement, `add` the child with your own `layoutProps = { anchors = { left = .., top = .. } }` (the overlay uses the [anchors layout](layouts.md)).

---

## `GUI.Joystick`

Virtual analog stick. **Fixed** mode keeps the stick in the middle of the widget; **floating** mode turns the widget into a touch area and the stick appears wherever the finger lands.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `mode` | `"fixed"\|"floating"` | `"fixed"` | Fixed stick, or a stick that appears under the finger (give the widget a big `w`/`h`). |
| `radius` | `number` | `60` (or half the smaller side) | Travel of the knob in px. |
| `knobRadius` | `number` | `0.45 * radius` | Radius of the knob. |
| `deadzone` | `number` | `0.1` | Fraction of the radius read as zero; the rest is rescaled to 0..1. |
| `icon` | `string` | `nil` | Icon drawn on the knob (see [Icons](#icons)); also `iconSize` and `iconColor`. |
| `follow` | `boolean` | `false` | Dynamic stick: when the finger goes past the radius the base is dragged along, so the finger stays on the edge of the circle and the stick never runs out of travel. The base returns to its place on release. Works in both modes. |

### State

| Field | Description |
|---|---|
| `vx`, `vy` | Vector in -1..1. `x` grows to the right and `y` **down**, like the screen. |
| `magnitude` | 0..1 after the deadzone. |
| `angle` | Radians, `atan2(vy, vx)` (0 = right, π/2 = down). Kept after release. |

Methods: `getVector()` → `vx, vy`, `getAngle()`, `getMagnitude()`.

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"press"` | `{ vx, vy, magnitude, angle }` | The finger landed. |
| `"change"` | same | The vector changed (also back to zero on release). |
| `"release"` | same | The finger lifted. |

### Style keys

`base`, `baseBorder`, `knob`, `knobActive`, `knobBorder`.

### Example

```lua
local stick = GUI.Joystick.new({ radius = 64, deadzone = 0.15 })
stick:on("change", function(ev) player.moveX, player.moveY = ev.vx, ev.vy end)

-- or just read it every frame:
function love.update(dt)
    local vx, vy = stick:getVector()
    player.x = player.x + vx * speed * dt
    player.y = player.y + vy * speed * dt
end

-- a left-half floating stick
local area = GUI.Joystick.new({ mode = "floating", w = 400, h = 600, radius = 70 })
```

---

## `GUI.TouchButton`

Round action button, optionally with a cooldown (ability buttons). A press outside the circle (in a corner of the bounding box) is ignored.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `text` | `string` | `nil` | Label (centered). |
| `icon` | `string` | `nil` | Icon name, e.g. `"flat-icons-large:fire"` (wins over `text`). |
| `iconSize` / `iconColor` | `number` / `color` | half the button / white | Size in px and tint of the icon. |
| `size` | `number` | `64` | Side in px (or set `w`/`h`; the smaller side is the diameter). |
| `cooldown` | `number` | `nil` | Seconds. When `> 0`, every press starts it. |
| `showCooldownText` | `boolean` | `true` | Prints the remaining time over the pie. |

### Methods

| Method | Description |
|---|---|
| `isDown()` | `true` while held. |
| `startCooldown(seconds?)` | Starts the cooldown (default: the `cooldown` prop). |
| `resetCooldown()` | Clears it at once (no `"ready"` event). |
| `isCoolingDown()` / `getCooldown()` | Whether it is cooling down / seconds left. |
| `getCooldownFraction()` | `1` right after it starts, falling to `0`. |

While cooling down the button ignores presses and shows a dark pie that sweeps away clockwise with the time left. The label is hidden and only the countdown is printed; an icon stays, dimmed under the pie.

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"press"` | `{ x, y }` | The finger landed. |
| `"release"` | `{ x, y, inside, cancelled }` | The finger lifted (`inside`: still over the button). |
| `"action"` | `{ x, y }` | Lifted inside the button (a tap). |
| `"blocked"` | `{}` | Pressed while cooling down. |
| `"ready"` | `{}` | A cooldown ended. |

### Style keys

`face`, `facePressed`, `outline`, `outlineWidth`, `textColor`, `shade`, `shadeText`.

### Example

```lua
local jump = GUI.TouchButton.new({ text = "A", size = 72 })
jump:on("press", function() player:jump() end)
jump:on("release", function() player:endJump() end)

local dash = GUI.TouchButton.new({ icon = "star", size = 64, cooldown = 4 })
dash:on("press", function() player:dash() end)
```

---

## `GUI.ButtonCluster`

Group of up to four round buttons in a diamond, like the face buttons of a gamepad. Each finger drives its own button, so several can be held at once. The cluster takes no touches itself: the gaps fall through to what is underneath (e.g. a look pad).

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `buttons` | `table[]` | `{}` | Specs `{ id, text, icon, position, cooldown, ... }`. Every field except `position` becomes a `TouchButton` prop. |
| `size` | `number` | `150` | Side of the whole cluster. |
| `buttonRadius` | `number` | `0.2 * size` | Radius of each button. |

`position` is `"top"`, `"right"`, `"bottom"` or `"left"`. Specs without one take the free positions in the order bottom, right, left, top.

### Methods

| Method | Description |
|---|---|
| `getButton(idOrIndex)` | The `GUI.TouchButton` of a spec (to start a cooldown, change the text, ...). |
| `isDown(idOrIndex)` | `true` while that button is held. |

### Events Emitted

`"press"`, `"release"`, `"action"`, `"blocked"`, `"ready"` — the payload of the button plus `item` (the spec) and `index`.

### Example

```lua
local face = GUI.ButtonCluster.new({
    size = 170,
    buttons = {
        { id = "jump", text = "A" },                    -- bottom
        { id = "attack", text = "B" },                  -- right
        { id = "use", text = "X" },                     -- left
        { id = "skill", text = "Y", cooldown = 6 },     -- top
    },
})
face:on("press", function(ev) actions[ev.item.id]() end)
```

---

## `GUI.TouchPad`

Free-look area: dragging a finger reports movement deltas (camera, aim). Invisible by default; give it the area you want, e.g. the right half of the screen. Put it *under* the buttons so their gaps fall through to it.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `sensitivity` | `number` | `1` | Multiplier on the deltas. |
| `invertY` | `boolean` | `false` | Flips the vertical delta. |
| `inertia` | `number` | `0` | Decay rate (1/s). After the finger lifts the movement keeps going and fades out. `0` = off. |
| `tapTime` | `number` | `0.25` | Longest press, in seconds, that counts as a tap. |
| `tapSlop` | `number` | `10` | Farthest a tap may travel, in px. |
| `showArea` | `boolean` | `false` | Tints the whole area. |
| `showTouch` | `boolean` | `true` | Draws a ring under the finger. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"lookstart"` | `{ x, y }` | The finger landed. |
| `"look"` | `{ dx, dy, x, y }` | Movement in px (scaled by `sensitivity`, y flipped by `invertY`). Inertia frames after the release are also `"look"`. |
| `"lookend"` | `{ x, y }` | The finger lifted. |
| `"tap"` | `{ x, y }` | A short press that barely moved. |

### Example

```lua
local look = GUI.TouchPad.new({ w = 480, h = 720, sensitivity = 0.25, inertia = 6 })
look:on("look", function(ev) camera:rotate(ev.dx, ev.dy) end)
look:on("tap", function(ev) player:shoot() end)
```

---

## `GUI.TouchSlider`

Large finger-friendly slider (throttle, zoom, brake). The thumb jumps under the finger and follows it.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `orientation` | `"vertical"\|"horizontal"` | `"vertical"` | Vertical sliders have the maximum at the top. |
| `value` / `min` / `max` | `number` | `min` / `0` / `1` | Current value and range. |
| `returnTo` | `number` | `nil` | Value to spring back to when the finger lifts (`nil` = it stays where it was left). |
| `returnSpeed` | `number` | `4` | Spring-back speed in ranges per second; `0` = instantly. |
| `length` / `thickness` | `number` | `160` / `48` | Long and short side in px (or set `w`/`h`). |
| `icon` | `string` | `nil` | Icon drawn on the thumb; also `iconSize` and `iconColor`. |

### Methods and Events

| Member | Description |
|---|---|
| `setValue(v, silent?)` | Clamped; `silent = true` skips the event. |
| `getValue()` / `getFraction()` | The value / its position in 0..1. |
| `"press"`, `"change"` (`{ value }`), `"release"` | Events. |

### Example

```lua
local throttle = GUI.TouchSlider.new({ length = 200 })
throttle:on("change", function(ev) ship.thrust = ev.value end)

-- self-centering rudder
local rudder = GUI.TouchSlider.new({ orientation = "horizontal", min = -1, max = 1, returnTo = 0 })
```

---

## `GUI.RadialButton`

A `TouchButton` that opens a [`GUI.RadialMenu`](widgets-menus.md#guiradialmenu) while it is held, like the weapon wheel of a mobile game. **Hold** the button, **drag** toward a slice and **lift** to choose it. Lifting over the center hub chooses nothing. A quick tap (shorter than `holdTime`) is a normal `"action"`. The slice is picked by direction only, so dragging farther than the wheel still selects it.

It extends `TouchButton` (text, icon, size and cooldown work the same; here the cooldown starts after a choice).

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `items` | `table[]` | `{}` | Slices, as in `GUI.RadialMenu` (`{ id, text, icon, color, enabled, action }`). |
| `holdTime` | `number` | `0.15` | Seconds the finger must stay down before the wheel opens (`0` = on press). |
| `anchor` | `"touch"\|"button"` | `"touch"` | Center the wheel where the finger landed, or on the button. |
| `radial` | `table` | `{}` | Extra `GUI.RadialMenu` props (`innerRadius`, `outerRadius`, `startAngle`, `sweep`, `sliceGap`, ...). |

The wheel is kept inside the screen; direction is measured from the wheel's center, as drawn.

### Methods

`isMenuOpen()`, `getMenu()` → the open `GUI.RadialMenu` or `nil`.

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"open"` | `{}` | The wheel appeared. |
| `"change"` | `{ item, index }` | The highlighted slice changed. |
| `"select"` | `{ item, index }` | A slice was chosen (its `action` also runs). |
| `"cancel"` | `{}` | Lifted without a choice. |
| `"press"`, `"release"`, `"action"`, `"blocked"`, `"ready"` | | As in `TouchButton`. |

### Example

```lua
local wheel = GUI.RadialButton.new({
    text = "Items", size = 72, holdTime = 0.12,
    radial = { startAngle = -135, outerRadius = 110 }, -- first slice centered at the top
    items = {
        { id = "potion", text = "Potion" },
        { id = "bomb", text = "Bomb" },
        { id = "arrow", text = "Arrow" },
        { id = "torch", text = "Torch" },
    },
})
wheel:on("select", function(ev) player:equip(ev.item.id) end)
```

---

## `GUI.DPad`

Directional cross with 4 or 8 directions, like the pad of a retro console. Press anywhere on it and slide the finger: the direction follows the finger, so changing direction never needs a lift. The middle (the deadzone) is neutral.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `directions` | `4\|8` | `4` | With 8, the diagonals are directions too. |
| `size` | `number` | `140` | Side in px (or set `w`/`h`; the smaller side is the diameter). |
| `deadzone` | `number` | `0.2` | Neutral fraction of the radius around the center. |
| `icon` | `string` | `nil` | Replaces the arrows with an icon that is turned to point along each key (use one that points right, e.g. `"flat-icons-large:arrow_right"`). |
| `icons` | `table` | `nil` | `{ up = .., right = .., down = .., left = .. }`: one icon per key instead (they stay upright; a missing key keeps its arrow). |
| `iconSize` | `number` | `0.34 * radius` | Size of the icons in px. |

### State and Methods

| Member | Description |
|---|---|
| `dir` | `"up"`, `"down"`, `"left"`, `"right"` (and `"upleft"`, `"upright"`, `"downleft"`, `"downright"` with 8 directions), or `nil` when neutral. |
| `vx`, `vy` | `-1`, `0` or `1` (`y` grows **down**, like the screen). |
| `getDirection()` / `getVector()` | The direction name / `vx, vy`. |
| `isDown(name)` | `true` while held. A diagonal holds both of its parts: with `"upright"`, `isDown("up")` and `isDown("right")` are both `true`. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"press"` | `{ dir, vx, vy }` | The finger landed. |
| `"change"` | `{ dir, vx, vy, previous }` | The direction changed, including back to neutral (`dir = nil`). |
| `"release"` | `{ dir, vx, vy }` | The finger lifted. |

### Style keys

`plate`, `plateBorder`, `arm`, `armActive`, `armBorder`, `arrow`, `arrowActive`, `hub`, `thumb`, `outlineWidth`.

The pad is drawn as a round plate with four chamfered keys around a hub, like a console d-pad. The held keys light up (both parts of a diagonal) and a dot on the hub points where the thumb is.

### Example

```lua
local pad = GUI.DPad.new({ directions = 8, size = 150 })
pad:on("change", function(ev) player.moveX, player.moveY = ev.vx, ev.vy end)
-- or poll: if pad:isDown("left") then ... end
```

---

## `GUI.AimButton`

Ability button you aim by dragging, like the skills of a mobile MOBA. **Press** it, **drag** away from the center to aim (an aim ring, a line and a dot show where) and **lift** to cast. A quick tap, or a lift inside the deadzone, casts without aiming (`aimed = false`: the game picks the target, for example the nearest enemy).

It extends `TouchButton` (text, icon, size and cooldown work the same). The cooldown starts when the ability is **cast**, not when the finger lands. Disabling or hiding the button while it is held cancels the aim without casting.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `aimRadius` | `number` | `90` | Drag distance in px for the full range. |
| `deadzone` | `number` | `0.15` | Fraction of `aimRadius` that is not an aim. |

### State

| Field | Description |
|---|---|
| `vx`, `vy` | Direction scaled by the range, `-1..1` (`y` grows down). |
| `magnitude` | `0..1`, the range after the deadzone. |
| `angle` | Radians, `atan2(vy, vx)`. |
| `aiming` | `true` while the finger is past the deadzone. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"press"` | `{ x, y }` | The finger landed. |
| `"aim"` | `{ vx, vy, magnitude, angle, distance, aimed }` | The aim changed (`distance` = `magnitude * aimRadius`, in px). |
| `"cast"` | same | The finger lifted: use these values to throw the ability. |
| `"cancel"` | `{}` | The aim was cancelled (disabled/hidden), nothing was cast. |
| `"release"` | `{ x, y, inside, cancelled }` | The finger lifted (after `"cast"` or `"cancel"`). |
| `"blocked"`, `"ready"` | | As in `TouchButton`. |

### Style keys

`aimRing`, `aimLine`, `aimDot` (and the `TouchButton` ones). `icon`, `iconSize` and `iconColor` work as in `TouchButton`.

### Example

```lua
local fireball = GUI.AimButton.new({ text = "Fire", size = 72, cooldown = 4, aimRadius = 100 })
fireball:on("cast", function(ev)
    if ev.aimed then
        player:castAt(ev.vx, ev.vy, ev.distance)   -- toward the dragged direction, as far as the drag
    else
        player:castAtNearestEnemy()                -- a tap
    end
end)
```

---

## `GUI.SteeringWheel`

Steering wheel for racing and driving games. Put a finger on it and turn: the wheel follows how far the finger has turned around the center (not where it is), up to `maxAngle` on each side. On release it springs back to the center.

### Constructor Props

| Prop | Type | Default | Description |
|---|---|---|---|
| `size` | `number` | `160` | Side in px. |
| `maxAngle` | `number` | `90` | Degrees it can turn to each side. |
| `autoCenter` | `boolean` | `true` | Spring back to the center on release. |
| `returnSpeed` | `number` | `4` | Spring-back speed in ranges per second; `0` = instantly. |
| `icon` | `string` | `nil` | Icon drawn on the hub (upright); also `iconSize` and `iconColor`. |

### State and Methods

| Member | Description |
|---|---|
| `value` | `-1` (full left) to `1` (full right). |
| `angle` | Degrees, positive = clockwise. |
| `setAngle(deg, silent?)` / `setValue(v, silent?)` | Clamped; `silent = true` skips the event. |
| `getValue()` / `getAngle()` | The current value / angle. |

### Events Emitted

| Event | Payload | Description |
|---|---|---|
| `"press"` | `{ value, angle }` | The finger landed. |
| `"change"` | `{ value, angle }` | The wheel turned (also while it springs back). |
| `"release"` | `{ value, angle }` | The finger lifted. |

### Style keys

`rim`, `spoke`, `hub`, `mark`.

### Example

```lua
local wheel = GUI.SteeringWheel.new({ size = 170, maxAngle = 120 })
wheel:on("change", function(ev) car.steer = ev.value end)
```

---

## Look and icons

### Look

The controls are neutral, translucent white shapes meant to read over any game scene, so they **ignore the theme** (a theme's colors are made for panels, and a light theme would make them unreadable over a dark scene). Switching themes does not change them. Change the look of one control with `style`:

```lua
fireButton.style = { face = { 0.8, 0.1, 0.1, 0.6 }, outline = { 1, 1, 1, 0.9 }, outlineWidth = 3 }
stick.style = { knobActive = "@accent" }   -- a "@token" is resolved with the theme's colors
```

The keys are listed in each widget's section. A control with `enabled = false` is drawn faded.

### Icons

Every control that has a face can carry an icon from [`GUI.Icons`](core.md) by name (`icon = "set:name"`; the bare name searches the sets in order). The icons are drawn centered, scaled to `iconSize` and tinted with `iconColor` (white by default).

| Control | Props | Where the icon goes |
|---|---|---|
| `TouchButton`, `AimButton`, `RadialButton`, the buttons of `ButtonCluster` | `icon`, `iconSize` (default: half the button), `iconColor` | In the middle of the button, instead of `text`. An icon that does not exist falls back to the text. |
| `Joystick` | `icon`, `iconSize` (default `1.1 * knobRadius`), `iconColor` | On the knob, following it. |
| `DPad` | `icon` (turned to point along each key; use one that points right), `icons = { up, right, down, left }` (one per key, upright), `iconSize` (default `0.34 * radius`) | Instead of the arrow triangles. |
| `TouchSlider` | `icon`, `iconSize`, `iconColor` | On the thumb. |
| `SteeringWheel` | `icon`, `iconSize` (default `0.4 * radius`), `iconColor` | On the hub, upright. |

The library ships the Kenney **Mobile Controls** flat icons (CC0) in two sizes, made for this: `flat-icons-large` (96 px, sharp when scaled) and `flat-icons` (48 px). Write the set in the name (`"flat-icons-large:fire"`): a bare name that FatCow also has (such as `star`) finds the FatCow icon first.

`wrench` `volume` `volume_off` `play` `pause` `microphone` `crosshair` `target` `skull` `sword` `shield` `fire` `star` `key` `lock` `gear` `search` `chat` `menu` `close` `check` `save` `dollar` `music` `music_off` `steering_wheel` `tap` `dash` `rotate` `redo` `arrow_right` `chevrons_up` `fullscreen` `fullscreen_exit` `dots_6` `dots_9` `button_a` `button_b` `button_x` `button_y` `button_l` `button_r`

```lua
local fire = GUI.TouchButton.new({ icon = "flat-icons-large:fire", size = 72, cooldown = 4 })
local pad = GUI.DPad.new({ icon = "flat-icons-large:arrow_right" })          -- turned for each key
local stick = GUI.Joystick.new({ radius = 60, icon = "flat-icons-large:crosshair" })
```

---

## Putting it together

```lua
local GUI = require("love-gui")
local gui

function love.load()
    gui = GUI.new({ theme = "dark" })
    gui:attach()

    local controls = GUI.TouchControls.new({ margin = 28 })
    gui:add(controls)

    -- look area first, so it sits under the buttons and the gaps fall through to it
    controls:add(GUI.TouchPad.new({ w = 500, h = 800, layoutProps = { anchors = { right = 0, top = 0 } } }))

    local stick = controls:place(GUI.Joystick.new({ radius = 64 }), "bottomleft")
    local face = controls:place(GUI.ButtonCluster.new({
        size = 170,
        buttons = { { id = "jump", text = "A" }, { id = "attack", text = "B" }, { id = "skill", text = "Y", cooldown = 5 } },
    }), "bottomright")
    controls:place(GUI.RadialButton.new({
        text = "Items", items = { { text = "Potion" }, { text = "Bomb" }, { text = "Arrow" }, { text = "Torch" } },
        radial = { startAngle = -135 },
    }), "topright")

    stick:on("change", function(ev) player.dir.x, player.dir.y = ev.vx, ev.vy end)
    face:on("press", function(ev) player:perform(ev.item.id) end)
end
```

Declarative form (`GUI.build`): `TouchControls`, `Joystick`, `TouchButton`, `ButtonCluster`, `TouchPad`, `TouchSlider`, `RadialButton`, `DPad`, `AimButton` and `SteeringWheel` are available as `type` names.
