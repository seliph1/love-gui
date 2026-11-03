# Testing & Debugging Guide

`love-gui` includes built-in developer tools for real-time inspection, an automated unit test runner, and a layout/render performance benchmark.

---

## 1. Visual Debug Mode (F12)

Activate debug mode either through configuration or code:

```lua
-- Option A: Via gui:attach()
gui:attach({ debugKey = "f12" })

-- Option B: Programmatically
gui:setDebug(true)
```

### What Debug Mode Displays

- **Bounding Boxes**: Outlines every element in green (leaf widgets) and blue (containers).
- **Clipping Rectangles**: Highlights active scissor clip bounds.
- **Hover & Focus Targets**: Shows the current hovered element and keyboard focus target.
- **Performance HUD**: Displays current FPS, frame delta time (`dt`), layout recalculation times, and active element count.

---

## 2. In-App Property Inspector (`GUI.Inspector`)

`GUI.Inspector` allows live inspection and editing of any Lua table or widget at runtime.

```lua
local inspector = GUI.Inspector.new({
    target = myWidget,
    schema = {
        { key = "w", type = "number", label = "Width", min = 10, max = 800 },
        { key = "h", type = "number", label = "Height", min = 10, max = 600 },
        { key = "enabled", type = "boolean", label = "Enabled" },
        { key = "text", type = "string", label = "Text" },
    },
    w = 300, h = 400
})
```

---

## 3. Automated Test Suite

`love-gui` includes an extensive test suite verifying widgets, layout engines, events, keyboard navigation, markdown rendering, and themes.

### Running Tests

Execute the suite from the repository root:

```bash
# On Linux / macOS:
love . --test

# On Windows (prints console output directly):
lovec . --test
```

The process executes all test modules headless and exits with exit code `0` if all tests pass, or `1` on failure.

---

## 4. Performance Benchmarks

Run the automated performance benchmark to measure layout calculation, element updates, hit-testing, and render throughput:

```bash
# Run all benchmarks:
love . --bench

# Filter to a specific benchmark (e.g. flex layout):
love . --bench flex
```

The benchmark creates 1,000 to 10,000 nested elements and reports execution time in milliseconds.

