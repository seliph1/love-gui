---@diagnostic disable
-- Benchmark reproduzível: `love . --bench` (ver docs/performance.md).
--
-- Mede, por cenário, o custo médio (ms) e a memória alocada (KB) de cada etapa do quadro:
--   layout (completo), layout ocioso (nada sujo), update, hitTest e draw.
-- O desenho usa o love.graphics real (num Canvas, sem vsync), então inclui o custo de
-- chamadas gráficas; os demais passos são CPU puro. Os números dependem da máquina:
-- compare sempre antes/depois na mesma máquina.
local GUI = require("love-gui")

local Bench = {}

local clock = (love and love.timer and love.timer.getTime) or os.clock

-- Executa fn() `n` vezes (após `warmup`) e retorna ms médios e KB médios alocados por chamada.
-- O GC fica parado durante a medição para que collectgarbage("count") conte só alocações.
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
-- Cenários: cada um recebe o contexto e monta a interface.
---------------------------------------------------------------------------

local scenes = {}

-- N linhas de (Label + Button + Checkbox) em colunas Flex dentro de uma área recortada.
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

-- Container com `overflow = "auto"` e muitos filhos posicionados livremente (sem engine), rolado
-- para o meio do conteúdo: mede o custo de desenho/hit-test de filhos fora da área visível.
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

-- Cadeia de containers Flex aninhados, com folhas no fundo.
function scenes.deep_nesting(ctx, depth)
    local w, h = ctx.root.w, ctx.root.h
    local parent = ctx:add(GUI.Container.new({ x = 0, y = 0, w = w, h = h }))
    for i = 1, depth do
        parent:setLayout(GUI.layout.Flex.new({
            direction = i % 2 == 0 and "row" or "column", gap = 2, padding = 2,
        }))
        parent:add(GUI.Label.new({ text = "nível " .. i, layoutProps = { height = 14 } }))
        local child = GUI.Container.new({ layoutProps = { grow = 1 } })
        parent:add(child)
        parent = child
    end
    parent:add(GUI.Button.new({ text = "fundo", x = 4, y = 4, w = 60, h = 22 }))
end

-- Grade com muitas células.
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

-- Lista virtualizada com muitos itens (só as linhas visíveis devem custar).
function scenes.big_list(ctx, count)
    local items = {}
    for i = 1, count do items[i] = "Linha " .. i end
    ctx:add(GUI.List.new({ x = 0, y = 0, w = ctx.root.w, h = ctx.root.h, items = items }))
end

-- Tabela virtualizada com muitas linhas.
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

-- Várias janelas sobrepostas, cada uma com um formulário.
function scenes.windows(ctx, count)
    for i = 1, count do
        local win = ctx:createWindow({
            title = "Janela " .. i, x = 10 + i * 18, y = 10 + i * 14, w = 260, h = 180,
        })
        local body = GUI.Container.new({ x = 0, y = 0, w = 260, h = 150 })
        body:setLayout(GUI.layout.Flex.new({ direction = "column", gap = 4, padding = 6 }))
        for j = 1, 5 do
            body:add(GUI.Button.new({ text = "Botão " .. j, layoutProps = { height = 22 } }))
        end
        win:add(body)
    end
end

-- Campo de texto focado (cursor piscando e seleção ativos) com `chars` caracteres.
-- multiline=false: TextInput de uma linha; true: TextArea sem quebra; "wrap": com quebra.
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
    field.field:setSelection(field.field:getTextLength(), field.field:getTextLength()) -- cursor no fim, como após colar
end

Bench.scenes = {
    { name = "flat_widgets (150 linhas, 450 widgets)", build = scenes.flat_widgets, arg = 150 },
    { name = "flat_widgets (1000 linhas, 3000 widgets)", build = scenes.flat_widgets, arg = 1000 },
    { name = "scroll_panel (5000 filhos)", build = scenes.scroll_panel, arg = 5000 },
    { name = "scroll_panel (20000 filhos)", build = scenes.scroll_panel, arg = 20000 },
    { name = "scroll_panel (50000 filhos)", build = scenes.scroll_panel, arg = 50000 },
    { name = "deep_nesting (profundidade 40)", build = scenes.deep_nesting, arg = 40 },
    { name = "grid (500 botões)", build = scenes.grid, arg = 500 },
    { name = "grid (2000 botões)", build = scenes.grid, arg = 2000 },
    { name = "grid (8000 botões)", build = scenes.grid, arg = 8000 },
    { name = "big_list (100000 itens)", build = scenes.big_list, arg = 100000 },
    { name = "big_table (50000 linhas)", build = scenes.big_table, arg = 50000 },
    { name = "windows (10 janelas)", build = scenes.windows, arg = 10 },
    { name = "text_input (13 mil chars, 1 linha)", build = textScene, arg = { chars = 13000 } },
    { name = "text_input (200 mil chars, 1 linha)", build = textScene, arg = { chars = 200000 } },
    { name = "text_area (13 mil chars, sem quebra)", build = textScene, arg = { chars = 13000, multiline = true } },
    { name = "text_area (200 mil chars, sem quebra)", build = textScene, arg = { chars = 200000, multiline = true } },
    { name = "text_area (13 mil chars, com quebra)", build = textScene, arg = { chars = 13000, multiline = "wrap" } },
}

---------------------------------------------------------------------------
-- Execução
---------------------------------------------------------------------------

local function countElements(el)
    local n = 1
    for _, c in ipairs(el.children) do n = n + countElements(c) end
    return n
end

-- Executa um cenário e retorna uma tabela com os resultados.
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
        ctx.root:invalidateLayout() -- só a raiz suja não recalcula tudo: força a árvore inteira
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
    love.graphics.setCanvas()

    ctx:destroy()
    canvas:release()
    return res
end

local function row(res)
    return ("  %-40s %7d  setup %8.2f | layout %8.3f ms %9.1f KB | ocioso %7.4f ms | update %7.3f ms %8.1f KB | hit %7.4f ms %7.2f KB | draw %8.3f ms %9.1f KB"):format(
        res.name, res.elements, res.setupMs, res.layoutMs, res.layoutKB, res.idleMs,
        res.updateMs, res.updateKB, res.hitMs, res.hitKB, res.drawMs, res.drawKB)
end

-- Roda todos os cenários (ou os que contêm `filter` no nome). Imprime e retorna os resultados.
function Bench.run(opts)
    opts = opts or {}
    print(("love-gui benchmark — %s, tema %s, %d iterações"):format(
        jit and jit.version or _VERSION, opts.theme or "dark", opts.iterations or 100))
    print("  (ms e KB são médias por chamada; elementos = tamanho total da árvore)")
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
