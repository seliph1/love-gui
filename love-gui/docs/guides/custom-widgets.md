# Creating Custom Widgets Guide

This guide walks through building custom widgets by extending `GUI.Widget`. You will learn how to handle sizing, custom rendering, event capture, and emitting semantic events.

---

## 1. The Anatomy of a Custom Widget

Every widget inherits from `GUI.Widget` (which inherits from `GUI.Element`):

```lua
local GUI = require("love-gui")

---@class RatingBar : GUI.Widget
local RatingBar = GUI.Widget:extend("RatingBar")
RatingBar.styleName = "ratingbar" -- Theme style identifier
RatingBar.defaultW = 120
RatingBar.defaultH = 24
```

---

## 2. Constructor & Properties (`create`)

Override `create(props)` to initialize default values:

```lua
function RatingBar:create(props)
    local el = GUI.Widget.create(self, props)
    el.rating = props and props.rating or 0
    el.maxStars = props and props.maxStars or 5
    el.starSize = props and props.starSize or 20
    el.focusable = true -- Participate in Tab navigation
    return el
end
```

---

## 3. Sizing & Measurement (`measureSelf`)

When placed in a Flex layout with `layoutProps = { width = "auto", height = "auto" }`, `measureSelf` informs the layout engine of your widget's ideal pixel dimensions:

```lua
function RatingBar:measureSelf(availW, availH)
    local w = self.maxStars * self.starSize + (self.maxStars - 1) * 4
    local h = self.starSize
    return w, h
end
```

---

## 4. Custom Drawing (`drawSelf`)

`drawSelf(renderer)` is called during the paint pass. `renderer` provides optimized drawing primitives that respect the current transformation and scissor stack:

```lua
function RatingBar:drawSelf(renderer)
    local activeCol = self:getStyle("accent") or { 1.0, 0.8, 0.1, 1 }
    local emptyCol = self:getStyle("border") or { 0.3, 0.3, 0.35, 1 }

    local curX = self.x
    local y = self.y + math.floor((self.h - self.starSize) * 0.5)

    for i = 1, self.maxStars do
        local isFilled = i <= self.rating
        local col = isFilled and activeCol or emptyCol
        local iconName = isFilled and "star" or "star_empty"

        -- Draw icon from built-in icon atlas:
        if not renderer:icon(iconName, curX, y, self.starSize, col) then
            -- Fallback circle if icon is missing:
            renderer:circle(curX + self.starSize * 0.5, y + self.starSize * 0.5, self.starSize * 0.4, col)
        end

        curX = curX + self.starSize + 4
    end

    -- Draw focus indicator ring if focused:
    if self.focused then
        local focusCol = self:getStyle("focusBorder") or { 0.2, 0.6, 1.0, 0.8 }
        renderer:border(self.x - 2, self.y - 2, self.w + 4, self.h + 4, focusCol, 2, 4)
    end
end
```

### Renderer Drawing Primitives

The `renderer` parameter provides:
- `renderer:rect(x, y, w, h, color, radius)`
- `renderer:border(x, y, w, h, color, width, radius)`
- `renderer:line(x1, y1, x2, y2, color, width)`
- `renderer:circle(cx, cy, radius, color, segments)`
- `renderer:icon(name, x, y, size, color)`
- `renderer:printIn(font, text, x, y, w, h, alignX, alignY, color)`
- `renderer:pushClip(x, y, w, h)` / `renderer:popClip()`
- `renderer:renderTo(canvas, fn)`: runs `fn` drawing into `canvas`, isolated from the clip and opacity of the frame

---

## 5. Event Handling & Semantic Events (`handleEvent`)

Handle user interactions and emit semantic events:

```lua
function RatingBar:handleEvent(ev)
    local t = ev.type

    if t == "mousedown" and ev.button == 1 then
        self:focus()
        self:_updateRatingFromMouse(ev.x)
        return true

    elseif t == "keydown" then
        if ev.key == "right" or ev.key == "up" then
            self:setRating(math.min(self.rating + 1, self.maxStars))
            return true
        elseif ev.key == "left" or ev.key == "down" then
            self:setRating(math.max(self.rating - 1, 0))
            return true
        end
    end
end

function RatingBar:_updateRatingFromMouse(globalX)
    local lx, _ = self:toLocal(globalX, 0)
    local step = self.starSize + 4
    local starIndex = math.floor(lx / step) + 1
    self:setRating(math.max(0, math.min(starIndex, self.maxStars)))
end

function RatingBar:setRating(val)
    if self.rating ~= val then
        self.rating = val
        -- Emit semantic "change" event:
        self:emit("change", { value = self.rating })
    end
end
```

---

## 6. Resource Destruction (`onDestroy`)

If your custom widget creates canvases, loads textures, or registers global listeners, clean them up in `onDestroy()`:

```lua
function RatingBar:onDestroy()
    -- Cleanup custom resources here:
    if self.myCanvas then
        self.myCanvas:release()
        self.myCanvas = nil
    end
end
```

---

## 7. Using Your Custom Widget

```lua
local rating = win:add(RatingBar.new({
    rating = 4,
    maxStars = 5,
    starSize = 24
}))

rating:on("change", function(ev)
    print("New user rating:", ev.value)
end)
```

