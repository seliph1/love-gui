-- 9-patch: desenha uma imagem em qualquer tamanho esticando só o centro e as bordas;
-- os quatro cantos mantêm o tamanho original.
--
--   local np = NinePatch.new(image, 4)                       -- margem igual nos 4 lados
--   local np = NinePatch.new(image, { 4, 3, 4, 5 })          -- esquerda, topo, direita, base
--   local np = NinePatch.new(image, { left = 4, top = 3, right = 4, bottom = 5 },
--                            { region = { 32, 0, 32, 32 } })  -- sub-região de um atlas
--   np:draw(x, y, w, h)
--
--- Margens são pixels da imagem de origem. Se o destino é menor que a soma das margens,
--- elas encolhem proporcionalmente (nunca há quads invertidos). Para pixel art, use
--- image:setFilter("nearest") e posições/tamanhos inteiros. Sem modo de ladrilhar: bordas
--- e centro são esticados.
---Imagem desenhável em qualquer tamanho esticando só o centro e as bordas.
---@class GUI.NinePatch
---@field left number
---@field top number
---@field right number
---@field bottom number
---@field sourceWidth number
---@field sourceHeight number
---@field image love.Image
---@field gfx table
---@field cells table
local NinePatch = {}
NinePatch.__index = NinePatch

local function readMargins(m)
    if type(m) == "number" then return m, m, m, m end
    assert(type(m) == "table", "NinePatch: margens devem ser número ou tabela")
    if m.left or m.top or m.right or m.bottom then
        return m.left or 0, m.top or 0, m.right or 0, m.bottom or 0
    end
    return m[1] or 0, m[2] or 0, m[3] or 0, m[4] or 0
end

--- opts.region = {x, y, w, h}: sub-retângulo da imagem (padrão: a imagem inteira).
--- opts.graphics: substituto de love.graphics (para testes).
---@param image love.Image
---@param margins number|number[]|GUI.InsetsTable  # pixels da imagem
---@param opts? { region?: GUI.Rect, graphics?: table }
---@return GUI.NinePatch
function NinePatch.new(image, margins, opts)
    opts = opts or {}
    local gfx = opts.graphics or love.graphics
    local iw, ih = image:getWidth(), image:getHeight()
    local rx, ry, rw, rh = 0, 0, iw, ih
    if opts.region then rx, ry, rw, rh = opts.region[1], opts.region[2], opts.region[3], opts.region[4] end
    assert(rx >= 0 and ry >= 0 and rw > 0 and rh > 0 and rx + rw <= iw and ry + rh <= ih,
        "NinePatch: região fora da imagem")

    local l, t, r, b = readMargins(margins)
    assert(l >= 0 and t >= 0 and r >= 0 and b >= 0, "NinePatch: margens negativas")
    assert(l + r <= rw and t + b <= rh, "NinePatch: margens maiores que a imagem")

    -- Colunas/linhas de origem: [início, tamanho]. Células com tamanho 0 são omitidas.
    local cols = { { 0, l }, { l, rw - l - r }, { rw - r, r } }
    local rows = { { 0, t }, { t, rh - t - b }, { rh - b, b } }
    local cells = {}
    for ri = 1, 3 do
        for ci = 1, 3 do
            local c, rr = cols[ci], rows[ri]
            if c[2] > 0 and rr[2] > 0 then
                cells[#cells + 1] = {
                    ci = ci, ri = ri, sw = c[2], sh = rr[2],
                    quad = gfx.newQuad(rx + c[1], ry + rr[1], c[2], rr[2], iw, ih),
                }
            end
        end
    end

    return setmetatable({
        image = image, gfx = gfx, cells = cells,
        left = l, top = t, right = r, bottom = b,
        sourceWidth = rw, sourceHeight = rh,
    }, NinePatch)
end

--- Tamanho mínimo em que as margens ainda não encolhem.
---@return number w
---@return number h
function NinePatch:getMinSize()
    return self.left + self.right, self.top + self.bottom
end

---@return number left
---@return number top
---@return number right
---@return number bottom
function NinePatch:getMargins()
    return self.left, self.top, self.right, self.bottom
end

-- Divide `total` em (início, meio, fim) dado os tamanhos `a` e `c` das pontas.
local function split(total, a, c)
    local sum = a + c
    if total >= sum then return a, total - sum, c end
    if sum == 0 then return 0, total, 0 end
    local k = total / sum -- encolhe as pontas proporcionalmente; meio some
    return a * k, 0, c * k
end

local DX, DW, DY, DH = {}, {}, {}, {}

--- Desenha em (x, y, w, h). `gfx` opcional (padrão: o do construtor). A cor atual do
--- love.graphics (setColor) modula a imagem.
---@param x number
---@param y number
---@param w number
---@param h number
---@param gfx? table
function NinePatch:draw(x, y, w, h, gfx)
    if w <= 0 or h <= 0 then return end
    gfx = gfx or self.gfx
    local image = self.image
    local c1, c2, c3 = split(w, self.left, self.right)
    local r1, r2, r3 = split(h, self.top, self.bottom)
    -- buffers reutilizados: o draw não é reentrante e roda centenas de vezes por quadro
    local dx, dw, dy, dh = DX, DW, DY, DH
    dx[1], dx[2], dx[3] = x, x + c1, x + c1 + c2
    dw[1], dw[2], dw[3] = c1, c2, c3
    dy[1], dy[2], dy[3] = y, y + r1, y + r1 + r2
    dh[1], dh[2], dh[3] = r1, r2, r3
    for _, cell in ipairs(self.cells) do
        local cw, ch = dw[cell.ci], dh[cell.ri]
        if cw > 0 and ch > 0 then
            gfx.draw(image, cell.quad, dx[cell.ci], dy[cell.ri], 0, cw / cell.sw, ch / cell.sh)
        end
    end
end

return NinePatch
