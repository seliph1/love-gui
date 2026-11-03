# Theming & Styling Guide

`love-gui` features a multi-tiered styling engine supporting dark and light palettes, classic OS aesthetics (Windows 95/98), custom color tokens, 9-patch slice textures, and sprite skin packages.

---

## 1. Built-in Themes

`love-gui` ships with five production-ready built-in themes:

| Theme Name | Style / Aesthetic |
|---|---|
| `"dark"` | Modern dark mode with soft gray surfaces and blue accents (default). |
| `"light"` | Clean modern light theme with white panels and crisp contrast. |
| `"win98"` | Authentic retro Windows 95/98 beveled 3D borders and classic button physics. |
| `"classic"` | Minimalist flat high-contrast theme. |
| `"moon"` | Deep indigo and slate dark palette with neon accents. |

### Switching Themes

Specify the theme upon creation or switch it dynamically at runtime:

```lua
-- At creation:
local gui = GUI.new({ theme = "win98" })

-- Dynamically at runtime:
gui:setTheme("dark")
```

---

## 2. Style Precedence Hierarchy

Styles are resolved in order of priority:

```
+--------------------------------------------------------+
| 1. Instance Override:  el.style = { ... }              | (Highest priority)
+---------------------------+----------------------------+
                            |
+---------------------------v----------------------------+
| 2. Theme Widget Style:  theme.styles[el.styleName]     |
+---------------------------+----------------------------+
                            |
+---------------------------v----------------------------+
| 3. Global Palette Tokens: theme.colors[token]          | (Base fallback)
+--------------------------------------------------------+
```

### Instance Style Overrides

Override properties on individual elements without altering global theme styles:

```lua
local dangerBtn = GUI.Button.new({
    text = "Delete",
    style = {
        bg = { 0.8, 0.2, 0.2, 1 },
        hoverBg = { 0.9, 0.3, 0.3, 1 },
        fg = { 1, 1, 1, 1 },
        radius = 8
    }
})
```

---

## 3. Visual States

Interactive widgets calculate their style using visual states:

- **normal**: Default idle state.
- **hover**: Mouse cursor is positioned over the widget.
- **pressed**: Left mouse button is currently held down over the widget.
- **focused**: Element holds keyboard or gamepad focus.
- **checked**: Checkbox/Radio/Toggle is active (`checked = true`).
- **disabled**: Element has `enabled = false` (ignores input and renders with muted colors).

Common style keys:
- `bg`, `hoverBg`, `activeBg`, `disabledBg`
- `fg`, `hoverFg`, `activeFg`, `disabledFg`
- `border`, `hoverBorder`, `focusBorder`
- `radius`, `padding`, `borderWidth`

---

## 4. 9-Patch Textures (`GUI.NinePatch`)

For skinnable retro UIs, fantasy RPG frames, or sci-fi borders, `love-gui` supports **9-Patch slice scaling**:

```
+-----------+--------------------+-----------+
| Top-Left  |     Top-Edge       | Top-Right |  <- Fixed height corner margins
+-----------+--------------------+-----------+
| Left-Edge |   Center Fill      | Right-Edge|  <- Stretches or tiles
+-----------+--------------------+-----------+
| Bot-Left  |    Bottom-Edge     | Bot-Right |  <- Fixed height corner margins
+-----------+--------------------+-----------+
```

### Loading and Rendering a 9-Patch

```lua
local patch = GUI.NinePatch.new({
    image = "assets/ui/button_frame.png",
    left = 6, top = 6, right = 6, bottom = 6
})

-- Draw scaled to any dimension without corner distortion:
patch:draw(x, y, width, height)
```

---

## 5. Registering a Custom Theme

Register a custom theme via `GUI.registerTheme(name, definition)`:

```lua
GUI.registerTheme("cyberpunk", {
    colors = {
        window = { 0.05, 0.05, 0.08, 1 },
        surface = { 0.1, 0.1, 0.14, 1 },
        accent = { 1.0, 0.8, 0.0, 1 },    -- Neon yellow
        fg = { 0.9, 0.9, 0.95, 1 },
        border = { 0.25, 0.25, 0.35, 1 },
    },
    styles = {
        button = {
            bg = { 0.15, 0.15, 0.22, 1 },
            hoverBg = { 0.25, 0.25, 0.35, 1 },
            activeBg = { 1.0, 0.8, 0.0, 1 },
            activeFg = { 0.0, 0.0, 0.0, 1 },
            fg = { 1.0, 0.8, 0.0, 1 },
            radius = 0,
            borderWidth = 1,
            border = { 1.0, 0.8, 0.0, 0.6 }
        }
    }
})

gui:setTheme("cyberpunk")
```

