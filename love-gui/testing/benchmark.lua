---@diagnostic disable
-- Reproducible benchmark: `love . --bench` (see docs/performance.md).
--
-- Measures, per scenario, the average cost (ms) and the allocated memory (KB) of each frame stage:
--   layout (full), idle layout (nothing dirty), update, hitTest and draw.
-- Drawing uses the real love.graphics (on a Canvas, without vsync), so it includes the cost of
-- graphics calls; the other steps are pure CPU. The numbers depend on the machine:
-- always compare before/after on the same machine.
local GUI = require("love-gui")

local Bench = {}

local clock = (love and love.timer and love.timer.getTime) or os.clock

-- Runs fn() `n` times (after `warmup`) and returns average ms and average KB allocated per call.
-- The GC is stopped during measurement so that collectgarbage("count") counts only allocations.
local function measure(fn, n, warmup)
    for _ = 1, warmup or 3 do fn() end
    collectgarbage("collect")
    collectgarbage("stop")
    local mem0 = collectgarbage("count")
    local t0 = clock()
    for _ = 1, n do fn() end
    local t1 = clock()
    local mem1 = collectgarbage("count")
    collectgarbage("restart")
    return (t1 - t0) * 1000 / n, (mem1 - mem0) / n
end

---------------------------------------------------------------------------
-- Scenarios: each one receives the context and builds the interface.
---------------------------------------------------------------------------

local scenes = {}

-- N rows of (Label + Button + Checkbox) in Flex columns inside a clipped area.
function scenes.flat_widgets(ctx, count)
    local w, h = ctx.root.w, ctx.root.h
    local panel = GUI.Container.new({ x = 0, y = 0, w = w, h = h, clipChildren = true })
    panel:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 2, padding = 4 }))
    ctx:add(panel)
    for i = 1, count do
        local row = GUI.Container.new({ w = w - 8, h = 22 })
        row:setLayout(GUI.layout.Flex.new({ direction = "row", gap = 4, align = "stretch" }))
        row:add(GUI.Label.new({ text = "Item " .. i, layoutProps = { width = 80 } }))
        row:add(GUI.Button.new({ text = "OK", layoutProps = { width = 60 } }))
        row:add(GUI.Checkbox.new({ text = "marcar", layoutProps = { grow = 1 } }))
        panel:add(row)
    end
end

-- Container with `overflow = "auto"` and many freely positioned children (no engine), scrolled
-- to the middle of the content: measures the drawing/hit-test cost of children outside the visible area.
function scenes.scroll_panel(ctx, count)
    local w, h = ctx.root.w, ctx.root.h
    local panel = ctx:add(GUI.Container.new({ x = 0, y = 0, w = w, h = h, overflow = "auto" }))
    local cols = 12
    for i = 1, count do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        panel:add(GUI.Button.new({ text = tostring(i), x = col * 70, y = row * 26, w = 66, h = 22 }))
    end
    ctx:layout()
    local _, maxY = panel:getScrollRange()
    panel:scrollTo(0, maxY / 2)
end

-- Chain of nested Flex containers, with leaves at the bottom.
function scenes.deep_nesting(ctx, depth)
    local w, h = ctx.root.w, ctx.root.h
    local parent = ctx:add(GUI.Container.new({ x = 0, y = 0, w = w, h = h }))
    for i = 1, depth do
        parent:setLayout(GUI.layout.Flex.new({
            direction = i % 2 == 0 and "row" or "column", gap = 2, padding = 2,
        }))
        parent:add(GUI.Label.new({ text = "level " .. i, layoutProps = { height = 14 } }))
        local child = GUI.Container.new({ layoutProps = { grow = 1 } })
        parent:add(child)
        parent = child
    end
    parent:add(GUI.Button.new({ text = "fundo", x = 4, y = 4, w = 60, h = 22 }))
end

-- Grid with many cells.
function scenes.grid(ctx, count)
    local w, h = ctx.root.w, ctx.root.h
    local cols = 20
    local rows = math.ceil(count / cols)
    local grid = ctx:add(GUI.Container.new({ x = 0, y = 0, w = w, h = h }))
    local c, r = {}, {}
    for i = 1, cols do c[i] = "1fr" end
    for i = 1, rows do r[i] = 20 end
    grid:setLayout(GUI.layout.Grid.new({ columns = c, rows = r, gap = 1 }))
    for i = 1, count do
        grid:add(GUI.Button.new({ text = tostring(i) }))
    end
end

-- Virtualized list with many items (only the visible rows should cost anything).
function scenes.big_list(ctx, count)
    local items = {}
    for i = 1, count do items[i] = "Linha " .. i end
    ctx:add(GUI.List.new({ x = 0, y = 0, w = ctx.root.w, h = ctx.root.h, items = items }))
end

-- Virtualized table with many rows.
function scenes.big_table(ctx, count)
    local rows = {}
    for i = 1, count do rows[i] = { name = "Nome " .. i, age = i % 90, city = "Cidade " .. i % 50 } end
    ctx:add(GUI.Table.new({
        x = 0, y = 0, w = ctx.root.w, h = ctx.root.h,
        columns = {
            { title = "Nome", key = "name", width = 200, sortable = true },
            { title = "Idade", key = "age", width = 80, sortable = true },
            { title = "Cidade", key = "city" },
        },
        rows = rows,
    }))
end

-- Several overlapping windows, each with a form.
function scenes.windows(ctx, count)
    for i = 1, count do
        local win = ctx:createWindow({
            title = "Janela " .. i, x = 10 + i * 18, y = 10 + i * 14, w = 260, h = 180,
        })
        local body = GUI.Container.new({ x = 0, y = 0, w = 260, h = 150 })
        body:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 4, padding = 6 }))
        for j = 1, 5 do
            body:add(GUI.Button.new({ text = "Button " .. j, layoutProps = { height = 22 } }))
        end
        win:add(body)
    end
end

-- Focused text field (blinking cursor and active selection) with `chars` characters.
-- multiline=false: single-line TextInput; true: TextArea without wrapping; "wrap": with wrapping.
-- One element that draws `count` arrows per frame, compared by technique: `Renderer:bitmap` (one rectangle per
-- run), `Renderer:mask` (cached image, tinted) and `Glyphs.draw` (mask + centering).
function scenes.glyphs(ctx, spec)
    local Glyphs = require("love-gui.render.glyphs")
    local rows = { "XXXXXXX", ".XXXXX.", "..XXX..", "...X..." }
    local pal = { X = { 1, 1, 1 } }
    local color = { 1, 1, 1 }
    local Probe = GUI.Element:extend()
    function Probe:drawSelf(r, x, y)
        local mode = spec.mode
        for i = 0, spec.count - 1 do
            local gx, gy = x + (i % 60) * 12, y + math.floor(i / 60) * 10
            if mode == "bitmap" then r:bitmap(gx, gy, rows, pal)
            elseif mode == "mask" then r:mask(gx, gy, rows, color)
            else Glyphs.draw(r, "down", gx, gy, 12, 10, color) end
        end
    end
    ctx:add(Probe:create({ x = 0, y = 0, w = ctx.root.w, h = ctx.root.h }))
end

local function textScene(ctx, spec)
    local line = "local x = require('love-gui.gui') -- texto de exemplo para medir o campo; "
    local parts, n = {}, 0
    while n < spec.chars do
        parts[#parts + 1] = line
        n = n + #line
        if spec.multiline then parts[#parts + 1] = "\n" end
    end
    local text = table.concat(parts)
    local props = { x = 0, y = 0, w = ctx.root.w, h = ctx.root.h / 2, text = text }
    if spec.multiline == true then props.wrap = false end
    local field = ctx:add((spec.multiline and GUI.TextArea or GUI.TextInput).new(props))
    ctx:update(0)
    ctx.focus:set(field)
    field.field:setSelection(field.field:getTextLength(), field.field:getTextLength()) -- cursor at the end, as after pasting
end

-- A Markdown document of `count` sections (headings, styled paragraphs, lists, quote, code, table),
-- scrolled to the middle. The widget only lays out when dirty, so `layoutSelf` is wrapped to make the
-- benchmark's layout stage measure the real thing (the parse is cached, as in use: text changes are rare
-- and width changes are what costs).
local MD_SECTION = [=[
## Section %d

A paragraph with **bold**, *italic*, `inline code`, a [link](https://love2d.org) and enough plain text to wrap over
several lines when the viewer is narrow, because real READMEs are mostly paragraphs like this one, again and again.

- first item with `code`
- second item with **bold** text
  - nested item

> A quote with *emphasis* inside it.

```lua
local function f(x)
  return x * 2 -- comment
end
```

| name | value | notes |
|------|:-----:|------:|
| a    | 1     | first |
| b    | 2     | second |

]=]

function scenes.markdown(ctx, count)
    local parts = {}
    for i = 1, count do parts[i] = MD_SECTION:format(i) end
    local md = ctx:add(GUI.Markdown.new({ x = 0, y = 0, w = ctx.root.w, h = ctx.root.h, text = table.concat(parts) }))
    local layoutSelf = md.layoutSelf
    md.layoutSelf = function(self) self._dirty = true; layoutSelf(self) end
    ctx:update(0)
    md:scrollTo(md:getContentHeight() / 2)
end

function scenes.inspector(ctx)
    local crate = { name = "Crate", health = 80, speed = 3.5, mass = 12, solid = true, mode = "walk",
        tint = { 0.9, 0.6, 0.2 }, pos = { x = 4, y = 7 }, tags = { "wood", "loot" } }
    local insp = ctx:add(GUI.Inspector.new({ x = 10, y = 10, w = 400, h = 500, title = "Crate", subtitle = "demo object" }))
    insp:setTarget(crate, {
        { key = "name", category = "Identity" },
        { key = "tags", type = "stringlist", category = "Identity", rows = 3 },
        { key = "health", type = "range", min = 0, max = 100, step = 1, default = 100, category = "Stats" },
        { key = "speed", type = "number", min = 0, max = 20, step = 0.1, default = 2, category = "Stats" },
        { key = "mass", type = "int", min = 1, max = 500, default = 10, category = "Stats" },
        { key = "solid", type = "bool", default = true, category = "Physics" },
        { key = "mode", type = "enum", options = { "idle", "walk", "run" }, default = "idle", category = "Physics",
            enabled = function(t) return t.solid end },
        { key = "tint", type = "color", default = { 1, 1, 1 }, category = "Appearance" },
        { key = "pos", type = "vec2", step = 0.5, category = "Transform" },
    })
    ctx:update(0)
    ctx:layout()
end

Bench.scenes = {
    { name = "inspector (showcase)", build = scenes.inspector },
    { name = "flat_widgets (150 rows, 450 widgets)", build = scenes.flat_widgets, arg = 150 },
    { name = "flat_widgets (1000 rows, 3000 widgets)", build = scenes.flat_widgets, arg = 1000 },
    { name = "scroll_panel (5000 children)", build = scenes.scroll_panel, arg = 5000 },
    { name = "scroll_panel (20000 children)", build = scenes.scroll_panel, arg = 20000 },
    { name = "scroll_panel (50000 children)", build = scenes.scroll_panel, arg = 50000 },
    { name = "deep_nesting (depth 40)", build = scenes.deep_nesting, arg = 40 },
    { name = "grid (500 buttons)", build = scenes.grid, arg = 500 },
    { name = "grid (2000 buttons)", build = scenes.grid, arg = 2000 },
    { name = "grid (8000 buttons)", build = scenes.grid, arg = 8000 },
    { name = "big_list (100000 items)", build = scenes.big_list, arg = 100000 },
    { name = "big_table (50000 rows)", build = scenes.big_table, arg = 50000 },
    { name = "windows (10 windows)", build = scenes.windows, arg = 10 },
    { name = "markdown (20 sections, ~10 KB)", build = scenes.markdown, arg = 20 },
    { name = "markdown (100 sections, ~51 KB)", build = scenes.markdown, arg = 100 },
    { name = "glyphs bitmap (2000 arrows)", build = scenes.glyphs, arg = { count = 2000, mode = "bitmap" } },
    { name = "glyphs mask (2000 arrows)", build = scenes.glyphs, arg = { count = 2000, mode = "mask" } },
    { name = "glyphs Glyphs.draw (2000 arrows)", build = scenes.glyphs, arg = { count = 2000, mode = "glyphs" } },
    { name = "text_input (13k chars, 1 line)", build = textScene, arg = { chars = 13000 } },
    { name = "text_input (200k chars, 1 line)", build = textScene, arg = { chars = 200000 } },
    { name = "text_area (13k chars, no wrap)", build = textScene, arg = { chars = 13000, multiline = true } },
    { name = "text_area (200k chars, no wrap)", build = textScene, arg = { chars = 200000, multiline = true } },
    { name = "text_area (13k chars, wrapped)", build = textScene, arg = { chars = 13000, multiline = "wrap" } },
}

---------------------------------------------------------------------------
-- Execution
---------------------------------------------------------------------------

local function countElements(el)
    local n = 1
    for _, c in ipairs(el.children) do n = n + countElements(c) end
    return n
end

-- Runs a scenario and returns a table with the results.
function Bench.runScene(scene, opts)
    opts = opts or {}
    local iters = opts.iterations or 100
    local W, H = opts.width or 960, opts.height or 600
    local canvas = love.graphics.newCanvas(W, H)
    local ctx = GUI.new({ width = W, height = H, theme = opts.theme or "dark" })

    local t0 = clock()
    scene.build(ctx, scene.arg)
    ctx:update(0)
    local setupMs = (clock() - t0) * 1000

    local res = { name = scene.name, elements = countElements(ctx.root), setupMs = setupMs }

    res.layoutMs, res.layoutKB = measure(function()
        ctx.root:invalidateLayout() -- only a dirty root does not recompute everything: force the whole tree
        local function dirty(el)
            el._layoutDirty = true
            for _, c in ipairs(el.children) do dirty(c) end
        end
        dirty(ctx.root)
        ctx:layout()
    end, math.max(5, math.floor(iters / 5)))

    res.idleMs, res.idleKB = measure(function() ctx:layout() end, iters * 10)
    res.updateMs, res.updateKB = measure(function() ctx:update(1 / 60) end, iters)

    local mx, my = W / 2, H / 2
    res.hitMs, res.hitKB = measure(function() ctx:hitTest(mx, my) end, iters * 10)

    love.graphics.setCanvas(canvas)
    res.drawMs, res.drawKB = measure(function()
        love.graphics.clear(0, 0, 0, 1)
        ctx:draw()
    end, iters)

    -- Breakdown allocations per element during draw
    if scene.name:find("inspector") then
        print("\n--- DETAILED DRAW PROBE ---")
        local function probe(name, fn)
            collectgarbage("collect"); collectgarbage("stop")
            local m0 = collectgarbage("count")
            for _ = 1, 1000 do fn() end
            local m1 = collectgarbage("count")
            collectgarbage("restart")
            print(string.format("  %-30s: %8.3f bytes/call", name, (m1 - m0) * 1024 / 1000))
        end

        local r = ctx.renderer
        local insp = ctx.root.children[1]
        probe("ctx:update(1/60)", function() ctx:update(1 / 60) end)
        probe("ctx:draw()", function() ctx:draw() end)
        probe("insp:draw (full tree)", function() insp:draw(r, 0, 0) end)
        probe("insp.body:draw (body tree)", function() insp.body:draw(r, 0, 0) end)
        probe("titleBar:drawSelf", function() insp.titleBar:drawSelf(r, 0, 0) end)
        probe("splitter:drawSelf", function() insp.splitter:drawSelf(r, 0, 0) end)
        probe("insp:drawOver", function() insp:drawOver(r, 0, 0) end)
        if #insp._groups > 0 then
            local g = insp._groups[1]
            probe("header:drawSelf", function() g.header:drawSelf(r, 0, 0) end)
            if #g.rows > 0 then
                local row = g.rows[1]
                if row.cell then probe("cell:drawSelf", function() row.cell:drawSelf(r, 0, 0) end) end
                if row.revert then probe("revert:drawSelf", function() row.revert:drawSelf(r, 0, 0) end) end
            end
        end

        for _, row in ipairs(insp._rows) do
            local k = row.kind or row.prop.type or "?"
            probe("row " .. k .. " (" .. tostring(row.key) .. "):draw", function()
                row.el:draw(r, 0, 0)
            end)
        end
        print("---------------------------\n")
    end

    love.graphics.setCanvas()

    ctx:destroy()
    canvas:release()
    return res
end

local function row(res)
    return ("  %-40s %7d  setup %8.2f | layout %8.3f ms %9.1f KB | idle %7.4f ms | update %7.3f ms %8.1f KB | hit %7.4f ms %7.2f KB | draw %8.3f ms %9.1f KB"):format(
        res.name, res.elements, res.setupMs, res.layoutMs, res.layoutKB, res.idleMs,
        res.updateMs, res.updateKB, res.hitMs, res.hitKB, res.drawMs, res.drawKB)
end

-- Runs all the scenarios (or those whose name contains `filter`). Prints and returns the results.
function Bench.run(opts)
    opts = opts or {}
    print(("love-gui benchmark — %s, theme %s, %d iterations"):format(
        jit and jit.version or _VERSION, opts.theme or "dark", opts.iterations or 100))
    print("  (ms and KB are per-call averages; elements = total size of the tree)")
    local results = {}
    for _, scene in ipairs(Bench.scenes) do
        if not opts.filter or scene.name:find(opts.filter, 1, true) then
            local res = Bench.runScene(scene, opts)
            results[#results + 1] = res
            print(row(res))
        end
    end
    return results
end

return Bench
