-- Painters do tema win98css: o desenho de cada parte dos widgets, com chanfros de 1-2 px em
-- quatro cores do sistema (`bevelHi/Light/Shadow/Dark`, definidas no tema). Cada função segue a
-- assinatura de `Style.paint`: fn(el, r, x, y, w, h, st, info). Cores e medidas continuam vindo
-- do estilo do elemento (`el:getStyle`), então um tema derivado muda a aparência só trocando
-- cores. Só usa as primitivas neutras do Renderer (rect, bitmap, gradient, dotRect).
local pkg = (...):gsub("%.draw$", "")
local Pixmaps = require(pkg .. ".pixmaps")
local Icons = require((pkg:gsub("%.themes%.win98css$", "")) .. ".render.icons")

local floor, max, min = math.floor, math.max, math.min

local P = {}

---------------------------------------------------------------------------
-- Chanfros
---------------------------------------------------------------------------

-- Papéis das cores de cada tipo: contorno externo (cima/esquerda, baixo/direita) e interno. Sem os
-- dois últimos, o chanfro tem 1 px; com `open`, a borda de baixo não é desenhada (abas).
local KINDS = {
    raised = { "hi", "dark", "light", "shadow" },       -- botões
    pressed = { "dark", "hi", "shadow", "light" },      -- botão pressionado
    sunken = { "shadow", "hi", "dark", "light" },       -- campos, listas, trilhos
    window = { "light", "dark", "hi", "shadow" },       -- moldura de janela
    etched = { "shadow", "hi", "hi", "shadow" },        -- grupos
    soft = { "shadow", "hi" },                          -- 1 px afundado (progresso)
    tab = { "hi", "dark", "light", "shadow", open = true },
}

local palettes = setmetatable({}, { __mode = "k" })

-- Cores `bevel*` do tema do elemento, montadas uma vez por tema.
local function palette(el)
    local theme = el:getContext().theme
    local p = palettes[theme]
    if not p then
        p = {
            hi = theme:color("bevelHi"), light = theme:color("bevelLight"),
            shadow = theme:color("bevelShadow"), dark = theme:color("bevelDark"),
        }
        palettes[theme] = p
    end
    return p
end

-- Quatro linhas de contorno. As de cima e da esquerda (tl) não cobrem o canto oposto: ele fica
-- com a cor de baixo/direita (br), como no Windows.
local function frame(r, x, y, w, h, tl, br, open)
    if w < 1 or h < 1 then return end
    r:rect(x, y, w - 1, 1, tl)
    r:rect(x, y, 1, open and h or h - 1, tl)
    r:rect(x + w - 1, y, 1, h, br)
    if not open then r:rect(x, y + h - 1, w, 1, br) end
end

local function bevel(el, r, kind, x, y, w, h)
    local k, p = KINDS[kind], palette(el)
    frame(r, x, y, w, h, p[k[1]], p[k[2]], k.open)
    if k[3] then frame(r, x + 1, y + 1, w - 2, k.open and h - 1 or h - 2, p[k[3]], p[k[4]], k.open) end
end

-- Preenche com a cor `prop` do estilo (padrão `bg`), se houver.
local function fill(el, r, x, y, w, h, prop)
    local c = el:getStyle(prop or "bg")
    if c then r:rect(x, y, w, h, c) end
end

-- Pixel art centralizada em (x, y, w, h), com a cor `color` no caractere "X".
local function glyph(r, rows, x, y, w, h, color, dx, dy)
    r:bitmap(x + floor((w - #rows[1]) / 2) + (dx or 0), y + floor((h - #rows) / 2) + (dy or 0), rows, { X = color })
end

-- Xadrez de 1 px (pixels alternados de c1 e c2) ancorado à tela: trilho das barras de rolagem.
-- Usa uma imagem 2x2 repetida; sem `love.image`/`newQuad` (testes), preenche com a média.
local tiles = setmetatable({}, { __mode = "k" })

local function checker(r, x, y, w, h, c1, c2)
    if w <= 0 or h <= 0 then return end
    local gfx = r.gfx
    local row = tiles[c1]
    if not row then row = setmetatable({}, { __mode = "k" }); tiles[c1] = row end
    local tile = row[c2]
    if tile == nil then
        tile = false
        if love and love.image and gfx.newImage and gfx.newQuad then
            local data = love.image.newImageData(2, 2)
            for py = 0, 1 do
                for px = 0, 1 do
                    local c = (px + py) % 2 == 0 and c1 or c2
                    data:setPixel(px, py, c[1], c[2], c[3], c[4] or 1)
                end
            end
            local image = gfx.newImage(data)
            image:setFilter("nearest", "nearest")
            image:setWrap("repeat", "repeat")
            tile = { image = image, quad = gfx.newQuad(0, 0, 2, 2, 2, 2) }
        end
        row[c2] = tile
    end
    if not tile then
        r:rect(x, y, w, h, { (c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2, (c1[3] + c2[3]) / 2 })
        return
    end
    tile.quad:setViewport(x % 2, y % 2, w, h, 2, 2) -- o viewport prende o padrão aos pixels da tela
    gfx.setColor(1, 1, 1, r.alpha)
    gfx.draw(tile.image, tile.quad, x, y)
end

---------------------------------------------------------------------------
-- Fundos (`paint`)
---------------------------------------------------------------------------

-- Fábrica: preenchimento + chanfro; `pressedKind` (opcional) vale com o botão pressionado.
local function box(kind, pressedKind)
    return function(el, r, x, y, w, h, st)
        fill(el, r, x, y, w, h)
        bevel(el, r, (pressedKind and st.pressed) and pressedKind or kind, x, y, w, h)
    end
end

P.button = box("raised", "pressed")
P.raised = box("raised")
P.field = box("sunken")
P.panel = box("etched")
P.window = box("window")
P.progress = box("soft")
P.header = box("raised")

-- só a moldura de um campo (`borderPaint`: redesenhada por cima dos filhos)
function P.fieldBorder(el, r, x, y, w, h) bevel(el, r, "sunken", x, y, w, h) end

-- Barra de título: degradê horizontal (azul na janela ativa, cinza na inativa) e o negrito
-- simulado do Windows (o texto de novo 1 px à direita; o normal é desenhado pela barra).
function P.titlebar(el, r, x, y, w, h, st)
    local theme = el:getContext().theme
    local from, to = "titleInactiveFrom", "titleInactiveTo"
    if st.checked then from, to = "titleActiveFrom", "titleActiveTo" end
    r:gradient(x, y, w, h, theme:color(from), theme:color(to))
    local win = el.window
    if not win then return end
    local pad = el:getStyle("padding", 6)
    local right = el.w
    for _, c in ipairs(el.children) do
        if c.visible and c.x < right then right = c.x end
    end
    local tx, tw = x + pad + 1, max(0, right - 2 * pad)
    local native = Icons.size(win.icon)
    if native > 0 then -- o texto começa depois do ícone (como em Titlebar:drawSelf)
        local off = (win.iconSize or native) + el:getStyle("iconGap", 4)
        tx, tw = tx + off, max(0, tw - off)
    end
    r:printIn(win.title, tx, y, tw, h, "left", el:getStyle("fg"),
        r:getFont(el:getStyle("fontSize", 14), el:getStyle("fontPath")))
end

---------------------------------------------------------------------------
-- Indicadores (`indicatorPaint`): Checkbox, Radio e Toggle
---------------------------------------------------------------------------

function P.checkbox(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
    if el.checked then
        r:bitmap(x + 2 + floor((w - 4 - 7) / 2), y + 2 + floor((h - 4 - 7) / 2), Pixmaps.check,
            { X = el:getStyle("mark") })
    end
end

function P.radio(el, r, x, y, w, h)
    local p = palette(el)
    local ox, oy = x + floor((w - 12) / 2), y + floor((h - 12) / 2)
    r:bitmap(ox, oy, Pixmaps.radio, { g = p.shadow, w = p.hi, k = p.dark, l = p.light, f = el:getStyle("bg") })
    if el.checked then r:bitmap(ox + 4, oy + 4, Pixmaps.radioDot, { X = el:getStyle("mark") }) end
end

-- trilho afundado (`bg`; `checked` do estilo troca a cor) e botão elevado que desliza
function P.toggle(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
    local kw, kh = h - 2, h - 4
    local kx = el.checked and x + w - 2 - kw or x + 2
    fill(el, r, kx, y + 2, kw, kh, "knobBg")
    bevel(el, r, "raised", kx, y + 2, kw, kh)
end

---------------------------------------------------------------------------
-- Dropdown
---------------------------------------------------------------------------

-- campo afundado; com foco, o texto selecionado ganha o realce (o `fg` do estado `focused`
-- do estilo já é o texto claro)
function P.dropdown(el, r, x, y, w, h, st)
    P.field(el, r, x, y, w, h, st)
    if st.focused and el:getSelectedItem() then
        r:rect(x + 2, y + 2, w - el:getStyle("arrowWidth", 20) - 2, h - 4, el:getStyle("selection"))
    end
end

-- botão da seta dentro do campo; afundado enquanto a lista está aberta
function P.dropdownArrow(el, r, x, y, w, h)
    local bx, by, bw, bh = x, y + 2, w - 2, h - 4
    local open = el:isOpen()
    fill(el, r, bx, by, bw, bh, "arrowBg")
    bevel(el, r, open and "pressed" or "raised", bx, by, bw, bh)
    glyph(r, Pixmaps.arrowDown, bx, by, bw, bh, el:getStyle("fg"), open and 1 or 0, open and 1 or 0)
end

---------------------------------------------------------------------------
-- Slider e ProgressBar
---------------------------------------------------------------------------

function P.sliderTrack(el, r, x, y, w, h)
    x, y = floor(x + 0.5), floor(y + 0.5)
    fill(el, r, x, y, w, h)
    bevel(el, r, "sunken", x, y, w, h)
end

function P.sliderThumb(el, r, x, y, w, h)
    x, y = floor(x + 0.5), floor(y + 0.5)
    fill(el, r, x, y, w, h, "thumb")
    bevel(el, r, "raised", x, y, w, h)
end

-- blocos de `fillBlock` px separados por `fillGap` px; só entram blocos inteiros
function P.progressFill(el, r, x, y, w, h)
    local block, gap = el:getStyle("fillBlock", 8), el:getStyle("fillGap", 2)
    local color = el:getStyle("fill")
    for k = 0, floor((w + gap) / (block + gap)) - 1 do
        r:rect(x + k * (block + gap), y, block, h, color)
    end
end

---------------------------------------------------------------------------
-- Scrollbar e SpinBox
---------------------------------------------------------------------------

function P.scrollTrack(el, r, x, y, w, h)
    checker(r, x, y, w, h, el:getStyle("bg"), el:getStyle("trackPattern"))
end

-- botão de seta; `dir` -1 = início (cima/esquerda), 1 = fim (baixo/direita)
local function scrollButton(dir)
    return function(el, r, x, y, w, h)
        local scrollable = el:isScrollable()
        local active = scrollable and el.pressed and el._held == dir
        fill(el, r, x, y, w, h, active and "buttonActive" or "button")
        bevel(el, r, active and "pressed" or "raised", x, y, w, h)
        if scrollable then
            local rows
            if el.vertical then rows = dir < 0 and Pixmaps.arrowUp or Pixmaps.arrowDown
            else rows = dir < 0 and Pixmaps.arrowLeft or Pixmaps.arrowRight end
            local off = active and 1 or 0
            glyph(r, rows, x, y, w, h, el:getStyle("arrow"), off, off)
        end
    end
end
P.scrollDec, P.scrollInc = scrollButton(-1), scrollButton(1)

function P.scrollThumb(el, r, x, y, w, h)
    fill(el, r, x, y, w, h, "thumb")
    bevel(el, r, "raised", x, y, w, h)
end

-- os dois botões empilhados do SpinBox, dentro da moldura do campo
function P.spin(el, r, x, y, w, h)
    local fb = el:getStyle("borderWidth", 2)
    local total = h - 2 * fb
    local half = floor(total / 2)
    for k = 0, 1 do
        local dir = k == 0 and 1 or -1
        local by, bh = y + fb + k * half, k == 0 and half or total - half
        local active = el.pressed and el._held == dir
        fill(el, r, x, by, w, bh, active and "buttonActive" or "button")
        bevel(el, r, active and "pressed" or "raised", x, by, w, bh)
        local off = active and 1 or 0
        glyph(r, k == 0 and Pixmaps.spinUp or Pixmaps.spinDown, x, by, w, bh, el:getStyle("arrow"), off, off)
    end
end

---------------------------------------------------------------------------
-- Tabs, Table e Tree
---------------------------------------------------------------------------

function P.tabBody(el, r, x, y, w, h)
    fill(el, r, x, y, w, h)
    bevel(el, r, "raised", x, y, w, h)
end

-- info: active, hover, index, minX, maxX. A aba ativa avança 2 px para os lados (dentro do
-- widget) e cobre a borda de cima do corpo; as outras terminam na linha do corpo.
function P.tab(el, r, x, y, w, h, st, info)
    local hh, bw = el:getHeaderHeight(), el:getStyle("borderWidth", 2)
    local ty, th = y, h
    local bg = el:getStyle("tabBg")
    if info.active then
        local lx, rx = max(x - 2, info.minX), min(x + w + 2, info.maxX)
        x, w, th = lx, rx - lx, hh
        bg = el:getStyle("activeBg") or el:getStyle("bg")
    else
        th = h - bw
        if info.hover then bg = el:getStyle("tabHoverBg", bg) end
    end
    r:rect(x, ty, w, th, bg)
    bevel(el, r, "tab", x, ty, w, th)
    if info.active and st.focused then
        r:dotRect(x + 3, ty + 3, w - 6, th - 6, el:getStyle("focusColor"))
    end
end

function P.tableHeader(el, r, x, y, w, h)
    fill(el, r, x, y, w, h, "headerBg")
    bevel(el, r, "raised", x, y, w, h)
end

-- caixa 9x9 com "-" (nó aberto) ou "+" (fechado)
function P.treeArrow(el, r, x, y, w, h, st, info)
    local bx, by = x + floor((w - 9) / 2), y + floor((h - 9) / 2)
    local fg = el:getStyle("fg")
    r:rect(bx, by, 9, 9, el:getStyle("bg"))
    r:border(bx, by, 9, 9, el:getStyle("arrowBoxColor", fg), 1)
    r:rect(bx + 2, by + 4, 5, 1, fg)
    if not info.expanded then r:rect(bx + 4, by + 2, 1, 5, fg) end
end

---------------------------------------------------------------------------
-- Separador, janela e foco
---------------------------------------------------------------------------

-- linha de sombra com a linha clara colada (relevo)
function P.separator(el, r, x, y, w, h)
    local t, fg, hi = el.thickness, el:getStyle("fg"), el:getStyle("highlight")
    if el.vertical then
        local sx = x + max(0, floor((w - t - 1) / 2))
        r:rect(sx, y, t, h, fg)
        r:rect(sx + t, y, 1, h, hi)
    else
        local sy = y + max(0, floor((h - t - 1) / 2))
        r:rect(x, sy, w, t, fg)
        r:rect(x, sy + t, w, 1, hi)
    end
end

-- ícones dos botões da barra de título (el.kind); descem 1 px com o botão pressionado
function P.windowGlyph(el, r, x, y, w, h)
    local rows = Pixmaps[el.kind]
    if not rows then return end
    local off = el.pressed and 1 or 0
    local fg = el:getStyle("fg")
    local dy = el.kind == "minimize" and (h - 5 - floor((h - #rows) / 2)) or 0 -- a barra fica embaixo
    glyph(r, rows, x, y, w, h, fg, off, dy + off)
end

-- foco: contorno pontilhado recuado `inset` px
function P.focus(inset)
    return function(el, r, x, y, w, h)
        if w - 2 * inset < 2 or h - 2 * inset < 2 then return end
        r:dotRect(x + inset, y + inset, w - 2 * inset, h - 2 * inset, el:getStyle("focusColor"))
    end
end

function P.noFocus() end

return P
