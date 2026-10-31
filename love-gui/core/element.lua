-- Elemento base da árvore da GUI.
--
-- Convenções:
--   * Elemento.new(props) cria; Subclasse = Element:extend() para derivar.
--   * Coordenadas (x, y) são locais ao pai. Filhos[1] é o fundo, o último é o topo.
--   * `scrollX/scrollY` (opcionais) deslocam o desenho e o hit-test dos filhos (ver Container).
--   * `childIndex` (opcional, core/spatial.lua) restringe desenho e hit-test aos filhos visíveis.
--   * Hooks para subclasses: updateSelf(dt), drawSelf(), layoutSelf(), onDestroy().
--   * remove() apenas desanexa; destroy() desanexa e destrói todos os descendentes.
local styleModule = (...):gsub("core%.element$", "render.style")
local Style = require(styleModule)
local Constraints = require((((...):gsub("core%.element$", "layout.constraints"))))
local layoutPrefix = (...):gsub("core%.element$", "layout")
local Layout = require(layoutPrefix .. ".base")

---Propriedades aceitas por `Element.new` / `Classe.new` (copiadas para o objeto).
---Os widgets estendem esta classe com as suas (`GUI.ButtonProps`, ...).
---@class GUI.ElementProps
---@field x? number
---@field y? number
---@field w? number
---@field h? number
---@field name? string                    # rótulo para depuração
---@field visible? boolean                # padrão true
---@field enabled? boolean                # padrão true; desativado não recebe eventos
---@field focusable? boolean              # pode receber foco de teclado
---@field hittable? boolean               # participa do hit-testing (padrão true)
---@field clipChildren? boolean           # recorta os filhos (desenho e mouse)
---@field opacity? number                 # 0..1, multiplica o alfa do elemento e dos filhos
---@field padding? GUI.Insets             # modelo de caixa (ver `getInsets`)
---@field borderWidth? GUI.Insets
---@field margin? GUI.Insets              # aplicada pelo layout do pai
---@field style? GUI.StyleTable           # estilo explícito da instância (maior precedência)
---@field styleName? string               # estilo do tema (a classe define o padrão)
---@field layoutProps? GUI.LayoutProps    # opções para o engine de layout do pai
---@field layoutIgnore? boolean           # o engine de layout do pai ignora este filho
---@field focusScope? boolean             # Tab/Shift+Tab circulam dentro deste elemento
---@field tabStop? boolean                # false = fora da ordem de Tab
---@field focusRing? boolean              # false = sem indicador de foco
---@field [string] any                    # propriedades próprias da subclasse

---Elemento base da árvore da GUI. Coordenadas `x, y` são locais ao pai; `w, h` é a caixa externa.
---Hooks opcionais para subclasses: `updateSelf`, `drawSelf`, `drawOver`, `layoutSelf`,
---`measureSelf`, `handleEvent`, `onDestroy`, `onThemeChanged`.
---@class GUI.Element : GUI.ElementProps
---@field parent GUI.Element|nil
---@field children GUI.Element[]          # [1] é o fundo, o último é o topo
---@field x number
---@field y number
---@field w number
---@field h number
---@field visible boolean
---@field enabled boolean
---@field focusable boolean
---@field hittable boolean
---@field clipChildren boolean
---@field name string|nil
---@field gx number|nil                   # posição global gravada no último `draw`
---@field gy number|nil
---@field scrollX number|nil              # deslocamento de rolagem dos filhos (Container)
---@field scrollY number|nil
---@field childIndex table|nil            # índice espacial (core/spatial.lua)
---@field defaultW? number                # tamanho padrão da classe quando `w` não é informado
---@field defaultH? number                # idem para `h`
---@field layoutEngine GUI.Layout|nil
---@field ctx GUI.Context|nil             # só na raiz da árvore
---@field super table                     # classe pai (em classes derivadas via `extend`)
---@field updateSelf? fun(self: GUI.Element, dt: number)
---@field drawSelf? fun(self: GUI.Element, r: GUI.Renderer, x: number, y: number)
---@field drawOver? fun(self: GUI.Element, r: GUI.Renderer, x: number, y: number)
---@field layoutSelf? fun(self: GUI.Element)
---@field measureSelf? fun(self: GUI.Element): number, number
---@field handleEvent? fun(self: GUI.Element, ev: GUI.Event)
---@field onDestroy? fun(self: GUI.Element)
---@field onThemeChanged? fun(self: GUI.Element, theme: GUI.Theme)
local Element = {}
Element.__index = Element

---Deriva uma subclasse (`local Button = Widget:extend()`).
---@generic T
---@param self T
---@return T
function Element:extend()
    local class = {}
    for k, v in pairs(self) do
        if k:sub(1, 2) == "__" and k ~= "__index" then class[k] = v end
    end
    class.__index = class
    class.super = self
    return setmetatable(class, self)
end

---@param props? GUI.ElementProps
---@return GUI.Element
function Element.new(props)
    return Element:create(props)
end

--- Construtor compartilhado: `Classe:create(props)` funciona para qualquer subclasse.
---@generic T
---@param self T
---@param props? table
---@return T
function Element:create(props)
    local el = setmetatable({
        parent = nil,
        children = {},
        x = 0, y = 0, w = 0, h = 0,
        visible = true,
        enabled = true,       -- desativado: não recebe eventos, mas ainda bloqueia cliques
        focusable = false,    -- pode receber foco de teclado
        hittable = true,      -- participa do hit-testing
        clipChildren = false, -- filhos fora dos limites deste elemento não recebem mouse
        name = nil,
        _destroyed = false,
        _layoutDirty = true,
    }, self)
    -- Tamanho padrão da classe (`defaultW/defaultH`) quando `w`/`h` não são informados.
    ---@type GUI.Element
    local class = self
    if class.defaultW and not (props and props.w) then el.w = class.defaultW end
    if class.defaultH and not (props and props.h) then el.h = class.defaultH end
    if props then
        for k, v in pairs(props) do el[k] = v end
    end
    -- Dimensão não informada em widget que sabe se medir: usa o tamanho do conteúdo.
    el._autoW = not (props and props.w) and class.measureSelf ~= nil and class.defaultW == nil
    el._autoH = not (props and props.h) and class.measureSelf ~= nil and class.defaultH == nil
    -- Tamanho pedido (não afetado pelo layout); base do tamanho preferido.
    el._prefW, el._prefH = el.w, el.h
    return el
end

---------------------------------------------------------------------------
-- Árvore
---------------------------------------------------------------------------

---@return boolean
function Element:isDestroyed()
    return self._destroyed
end

---@param other GUI.Element
---@return boolean
function Element:isDescendantOf(other)
    local p = self.parent
    while p do
        if p == other then return true end
        p = p.parent
    end
    return false
end

---Raiz da árvore a que o elemento pertence.
---@return GUI.Element
function Element:getRoot()
    local el = self
    while el.parent do el = el.parent --[[@as GUI.Element]] end
    return el
end

---Contexto da GUI (nil se o elemento está fora de uma árvore ligada a um contexto).
---@return GUI.Context|nil
function Element:getContext()
    return self:getRoot().ctx
end

---Posição de `child` em `children`, ou nil.
---@param child GUI.Element
---@return integer|nil
function Element:indexOf(child)
    for i, c in ipairs(self.children) do
        if c == child then return i end
    end
    return nil
end

--- Adiciona `child` ao topo (ou na posição `index`). Se já tiver outro pai, é movido.
--- Erros de uso (ciclo, elemento destruído, auto-adição) lançam erro.
---@generic T: GUI.Element
---@param child T
---@param index? integer  # posição (padrão: topo)
---@return T child
function Element:add(child, index)
    assert(type(child) == "table" and child.children, "add: child deve ser um Element")
    assert(not self._destroyed, "add: pai destruído")
    assert(not child._destroyed, "add: child destruído")
    assert(child ~= self, "add: elemento não pode ser filho de si mesmo")
    assert(not self:isDescendantOf(child), "add: ciclo — child é ancestral do pai")

    if child.parent then child.parent:remove(child) end

    local n = #self.children
    if index == nil or index > n then index = n + 1 end
    if index < 1 then index = 1 end
    table.insert(self.children, index, child)
    child.parent = self
    self:invalidateLayout()
    return child
end

--- Desanexa `child` sem destruí-lo. Retorna true se era filho.
---@param child GUI.Element
---@return boolean removed
function Element:remove(child)
    local i = self:indexOf(child)
    if not i then return false end
    table.remove(self.children, i)
    child.parent = nil
    self:invalidateLayout()
    return true
end

function Element:removeFromParent()
    if self.parent then self.parent:remove(self) end
end

---Move o elemento para o topo entre os irmãos.
function Element:bringToFront()
    local p = self.parent
    if p and p.children[#p.children] ~= self then p:add(self) end
end

---Move o elemento para o fundo entre os irmãos.
function Element:sendToBack()
    local p = self.parent
    if p and p.children[1] ~= self then p:add(self, 1) end
end

--- Anima propriedades deste elemento (ver render/animation.lua). Requer contexto.
---@param props table<string, number|GUI.Color>
---@param opts? GUI.TweenOptions
---@return GUI.Tween
function Element:animate(props, opts)
    local ctx = self:getContext()
    assert(ctx, "animate: elemento fora de um contexto")
    return ctx.animator:to(self, props, opts)
end

-- Destrói o elemento e todos os descendentes. Idempotente.
function Element:destroy()
    if self._destroyed then return end
    local ctx = self:getContext()
    if ctx then
        ctx.input:forget(self) -- hover/captura/foco, ainda com o elemento vivo
        ctx.animator:cancelTarget(self)
    end
    local children = self.children
    while #children > 0 do
        children[#children]:destroy() -- cada filho se desanexa do pai
    end
    if self.onDestroy then self:onDestroy() end
    self:removeFromParent()
    self._destroyed = true
    self._listeners = nil
    self.parent = nil
    self.ctx = nil
end

---------------------------------------------------------------------------
-- Estado de interação, eventos, foco e captura
---------------------------------------------------------------------------

--- Visível (ele e todos os ancestrais) e ligado a uma árvore com contexto.
---@return boolean
function Element:isShown()
    if self._destroyed then return false end
    local el = self
    while true do
        if not el.visible then return false end
        if not el.parent then return el.ctx ~= nil end
        el = el.parent
    end
end

--- Ativado de fato: ele e todos os ancestrais.
---@return boolean
function Element:isEnabled()
    local el = self
    while el do
        if not el.enabled then return false end
        el = el.parent
    end
    return true
end

---@param enabled boolean
function Element:setEnabled(enabled)
    self.enabled = not not enabled
end

--- Registra um listener. Retorna `fn` (útil para `off`).
---@param type GUI.EventType
---@param fn GUI.Listener
---@return GUI.Listener fn
function Element:on(type, fn)
    assert(not self._destroyed, "on: elemento destruído")
    local ls = self._listeners
    if not ls then ls = {}; self._listeners = ls end
    local list = ls[type]
    if not list then list = {}; ls[type] = list end
    list[#list + 1] = fn
    return fn
end

---Remove um listener registrado com `on`.
---@param type GUI.EventType
---@param fn GUI.Listener
---@return boolean removed
function Element:off(type, fn)
    local ls = self._listeners
    local list = ls and ls[type]
    if not list then return false end
    for i, f in ipairs(list) do
        if f == fn then
            -- copy-on-write: um despacho em andamento continua iterando a lista antiga
            local new = {}
            for j, g in ipairs(list) do
                if j ~= i then new[#new + 1] = g end
            end
            ls[type] = new
            return true
        end
    end
    return false
end

---Dá o foco de teclado ao elemento.
---@return boolean focused
function Element:focus()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.focus:set(self)
end

---Remove o foco se for este elemento.
function Element:blur()
    local ctx = self:getContext()
    if ctx and ctx.focus.focused == self then ctx.focus:clear() end
end

---@return boolean
function Element:isFocused()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.focus.focused == self
end

--- Faz todo o mouse ir para este elemento até releaseMouse() (arraste, redimensionamento).
---@return boolean captured
function Element:captureMouse()
    local ctx = self:getContext()
    return ctx ~= nil and ctx.input:capture(self)
end

function Element:releaseMouse()
    local ctx = self:getContext()
    if ctx then ctx.input:release(self) end
end

---------------------------------------------------------------------------
-- Geometria
---------------------------------------------------------------------------

---Define a posição local.
---@param x number
---@param y number
function Element:setPosition(x, y)
    if self.x == x and self.y == y then return end
    self.x, self.y = x, y
    -- Posição de um filho não altera o layout do próprio elemento, só o do pai.
    if self.parent then self.parent:invalidateLayout() end
end

--- Define o tamanho pedido. Layouts podem sobrescrever w/h, mas o pedido é preservado
--- em _prefW/_prefH (use sempre setSize, não atribua `el.w` diretamente).
---@param w number
---@param h number
function Element:setSize(w, h)
    self._prefW, self._prefH = w, h
    if self.w == w and self.h == h then return end
    self.w, self.h = w, h
    self:invalidateLayout() -- também sobe até os ancestrais
end

--- Uso interno dos layouts: aplica a caixa calculada sem alterar o tamanho pedido e sem
--- invalidar os ancestrais (o pai está no meio do próprio layout). Se o tamanho mudou, o
--- elemento fica sujo para refazer o layout dos filhos na mesma passada.
---@param x number
---@param y number
---@param w number
---@param h number
function Element:_setBounds(x, y, w, h)
    self.x, self.y = x, y
    if self.w ~= w or self.h ~= h then
        self.w, self.h = w, h
        self._layoutDirty = true
    end
end

---@param visible boolean
function Element:setVisible(visible)
    visible = not not visible
    if self.visible == visible then return end
    self.visible = visible
    if self.parent then self.parent:invalidateLayout() end
end

--- Posição global (soma dos x/y dos ancestrais, menos o deslocamento de rolagem `scrollX/scrollY`
--- de cada pai: um pai rolado em (sx, sy) desenha e testa os filhos deslocados em (-sx, -sy)).
---@return number gx
---@return number gy
function Element:getGlobalPosition()
    local gx, gy = self.x, self.y
    local p = self.parent
    while p do
        gx, gy = gx + p.x - (p.scrollX or 0), gy + p.y - (p.scrollY or 0)
        p = p.parent
    end
    return gx, gy
end

---@return number gx
---@return number gy
---@return number w
---@return number h
function Element:getGlobalBounds()
    local gx, gy = self:getGlobalPosition()
    return gx, gy, self.w, self.h
end

---Converte uma posição global para coordenadas locais deste elemento.
---@param gx number
---@param gy number
---@return number lx
---@return number ly
function Element:toLocal(gx, gy)
    local ox, oy = self:getGlobalPosition()
    return gx - ox, gy - oy
end

---@param gx number
---@param gy number
---@return boolean
function Element:containsGlobalPoint(gx, gy)
    local x, y, w, h = self:getGlobalBounds()
    return gx >= x and gy >= y and gx < x + w and gy < y + h
end

---------------------------------------------------------------------------
-- Modelo de caixa
--
-- `w/h` é sempre a caixa externa (como `box-sizing: border-box`). De fora para dentro:
-- margem (fora de w/h, aplicada pelo layout do pai), borda, padding, conteúdo.
--   borderWidth, padding, margin: número (todos os lados) ou { left, top, right, bottom }.
-- `borderWidth` e `padding` do elemento reduzem a área de conteúdo usada pelos engines e o
-- recorte dos filhos; sem eles (nil) nada muda. Valores só do tema não ocupam espaço.
---------------------------------------------------------------------------

local function setBox(self, key, value, parentToo)
    if self[key] == value then return self end
    self[key] = value
    self:invalidateLayout()
    if parentToo and self.parent then self.parent:invalidateLayout() end
    return self
end

---@param v GUI.Insets|nil
---@return self
function Element:setPadding(v) return setBox(self, "padding", v) end
---@param v GUI.Insets|nil
---@return self
function Element:setBorderWidth(v) return setBox(self, "borderWidth", v) end
---@param v GUI.Insets|nil
---@return self
function Element:setMargin(v) return setBox(self, "margin", v, true) end

--- Espaços da borda + padding: left, top, right, bottom.
---@return number left
---@return number top
---@return number right
---@return number bottom
function Element:getInsets()
    return Layout.boxInsets(self)
end

--- Área de conteúdo em coordenadas locais: x, y, w, h (w/h nunca negativos).
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getContentRect()
    local l, t, r, b = Layout.boxInsets(self)
    return l, t, math.max(self.w - l - r, 0), math.max(self.h - t - b, 0)
end

---Área de conteúdo em coordenadas globais.
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getGlobalContentRect()
    local gx, gy = self:getGlobalPosition()
    local x, y, w, h = self:getContentRect()
    return gx + x, gy + y, w, h
end

--- Retângulo (local) que recorta os filhos quando `clipChildren`: dentro da borda, incluindo o padding.
---@return number x
---@return number y
---@return number w
---@return number h
function Element:getClipRect()
    local l, t, r, b = Layout.insets(self.borderWidth)
    return l, t, math.max(self.w - l - r, 0), math.max(self.h - t - b, 0)
end

---------------------------------------------------------------------------
-- Estilo (ver render/style.lua para a precedência)
---------------------------------------------------------------------------

--- Valor resolvido da propriedade de estilo `prop` (instância > tema > `fallback`).
---@param prop string
---@param fallback? any
---@return any
function Element:getStyle(prop, fallback)
    return Style.resolve(self, prop, fallback)
end

---------------------------------------------------------------------------
-- Layout, atualização e desenho
---------------------------------------------------------------------------

-- Marca este elemento e os ancestrais como precisando de layout.
-- Invariante: todo elemento sujo tem pai sujo, então a subida pode parar cedo.
function Element:invalidateLayout()
    local el = self
    while el and not el._layoutDirty do
        el._layoutDirty = true
        el = el.parent
    end
    -- Mesmo se parou cedo, garante que a raiz avise o contexto.
    local ctx = self:getContext()
    if ctx then ctx.needsLayout = true end
end

-- Engines acessíveis pelo nome em setLayout("flex", opts) (carregados sob demanda).
local layoutNames = {
    absolute = "absolute", anchors = "anchors", flex = "flex", grid = "grid",
}

--- Define o engine de layout dos filhos (layout/*.lua); nil volta ao posicionamento manual.
--- Aceita um engine pronto (`GUI.layout.Flex.new{...}`) ou o nome + opções:
--- setLayout("flex", { direction = "column", gap = 6 }).
---@overload fun(self: GUI.Element, engine: "flex", opts?: GUI.FlexOptions): self
---@overload fun(self: GUI.Element, engine: "grid", opts?: GUI.GridOptions): self
---@overload fun(self: GUI.Element, engine: "anchors"|"absolute", opts?: table): self
---@overload fun(self: GUI.Element, engine: GUI.Layout|nil): self
---@param engine GUI.Layout|"absolute"|"anchors"|"flex"|"grid"|nil
---@param opts? GUI.FlexOptions|GUI.GridOptions|table  # opções do engine quando `engine` é um nome
---@return self
function Element:setLayout(engine, opts)
    if type(engine) == "string" then
        local name = layoutNames[engine]
        if not name then
            error("engine de layout desconhecido: '" .. engine .. "'", 2)
        end
        local cls = require(layoutPrefix .. "." .. name)
        engine = cls.new(opts)
    end
    self.layoutEngine = engine
    self:invalidateLayout()
    return self
end

--- Atalhos: container:flex({ direction = "column" }) == setLayout("flex", {...}).
---@param opts? GUI.FlexOptions
---@return self
function Element:flex(opts) return self:setLayout("flex", opts) end
---@param opts? GUI.GridOptions
---@return self
function Element:grid(opts) return self:setLayout("grid", opts) end
---@param opts? table
---@return self
function Element:anchors(opts) return self:setLayout("anchors", opts) end
---@param opts? table
---@return self
function Element:absolute(opts) return self:setLayout("absolute", opts) end

--- Mescla `props` em layoutProps (opções do filho para o engine do pai; nil remove a chave).
---@param props GUI.LayoutProps
function Element:setLayoutProps(props)
    local lp = self.layoutProps
    if not lp then lp = {}; self.layoutProps = lp end
    for k, v in pairs(props) do lp[k] = v end
    self:invalidateLayout()
    if self.parent then self.parent:invalidateLayout() end
end

--- Tamanho desejado pelo layout: layoutProps.width/height (number ou "auto" = medida do
--- conteúdo via measureSelf()/engine), senão o tamanho pedido; limitado por min/max.
---@return number w
---@return number h
function Element:getPreferredSize()
    local lp = self.layoutProps
    local w, h = self._prefW, self._prefH
    if (self._autoW and w == 0) or (self._autoH and h == 0) then
        local cw, ch = self:measureSelf()
        if self._autoW and w == 0 then w = cw end
        if self._autoH and h == 0 then h = ch end
    end
    if lp then
        local aw, ah = lp.width, lp.height
        if type(aw) == "number" then w = aw end
        if type(ah) == "number" then h = ah end
        if aw == "auto" or ah == "auto" then
            local cw, ch = 0, 0
            if self.measureSelf then cw, ch = self:measureSelf()
            elseif self.layoutEngine then cw, ch = self.layoutEngine:measure(self) end
            if aw == "auto" then w = cw end
            if ah == "auto" then h = ch end
        end
        local C = Constraints
        w, h = C.width(self, w), C.height(self, h)
    end
    return w, h
end

-- Aplica o engine de layout aos filhos. Container sobrescreve para `overflow`.
function Element:applyLayout()
    if self.layoutEngine then
        self.layoutEngine:apply(self)
        return
    end
    -- Sem engine: filhos sem tamanho informado ganham o tamanho do conteúdo.
    for _, child in ipairs(self.children) do
        if (child._autoW or child._autoH) and child.visible and not child.layoutIgnore then
            local w, h = child:getPreferredSize()
            child:_setBounds(child.x, child.y, w, h)
        end
    end
end

---Refaz o layout deste elemento e dos descendentes sujos.
function Element:layout()
    if not self._layoutDirty then return end
    self._layoutDirty = false
    self:applyLayout()
    if self.layoutSelf then self:layoutSelf() end
    -- layoutSelf pode ter redimensionado/alterado filhos; percorre o estado atual.
    for _, child in ipairs(self.children) do
        child:layout()
    end
end

---@param dt number
function Element:update(dt)
    if self.updateSelf then self:updateSelf(dt) end
    -- Itera tolerando que um filho se remova durante o update.
    local children = self.children
    local i = 1
    while i <= #children do
        local child = children[i]
        child:update(dt)
        if children[i] == child then i = i + 1 end
    end
end

--- Indicador de foco visual: contorno de 1px por dentro do elemento (estilo `focusColor`).
--- Desativável por instância com `focusRing = false` (ex.: campos de texto, que têm cursor).
---@param r GUI.Renderer
---@param x number
---@param y number
function Element:drawFocusRing(r, x, y)
    -- `focusPaint` (opcional, do tema): painter que desenha o indicador no lugar do padrão
    local paint = self:getStyle("focusPaint")
    if type(paint) == "function" then
        paint(self, r, x, y, self.w, self.h)
        return
    end
    if self.w < 6 or self.h < 6 then return end
    local color = self:getStyle("focusColor", { 0.4, 0.6, 1, 1 })
    r:border(x + 2, y + 2, self.w - 4, self.h - 4, color, 1, 0)
end

--- r: Renderer (opcional — sem ele não há clipping nem controle de estado gráfico);
--- ox, oy: origem global do pai. Guarda a posição global em self.gx/self.gy.
--- drawSelf(r, gx, gy) desenha dentro de (gx, gy, self.w, self.h).
---@param r GUI.Renderer  # pode ser nil em testes (sem clipping nem controle de estado)
---@param ox? number
---@param oy? number
function Element:draw(r, ox, oy)
    if not self.visible then return end
    local gx, gy = (ox or 0) + self.x, (oy or 0) + self.y
    self.gx, self.gy = gx, gy

    -- `opacity` (0..1, padrão 1) multiplica o alfa deste elemento e dos descendentes.
    local prevAlpha
    local opacity = self.opacity
    if r and opacity and opacity < 1 then
        if opacity <= 0 then return end
        prevAlpha = r.alpha
        r.alpha = prevAlpha * opacity
    end

    if self.drawSelf and (not r or r:isVisible(gx, gy, self.w, self.h)) then
        if r then r:resetState() end
        self:drawSelf(r, gx, gy)
        if r and r.focusEl == self and self.focusRing ~= false then
            self:drawFocusRing(r, gx, gy)
        end
    end

    local clipped = r and self.clipChildren
    local pushed
    if clipped then
        if self.borderWidth then
            local cx0, cy0, cw0, ch0 = self:getClipRect()
            pushed = r:pushClip(gx + cx0, gy + cy0, cw0, ch0)
        else
            pushed = r:pushClip(gx, gy, self.w, self.h)
        end
    end
    if clipped and not pushed then
        r:popClip() -- recorte vazio: nada dos filhos seria visível
        if prevAlpha then r.alpha = prevAlpha end
        return
    end
    local cx, cy = gx - (self.scrollX or 0), gy - (self.scrollY or 0)
    local index = self.childIndex
    if index and not self._layoutDirty then
        -- `childIndex` (core/spatial.lua): só os filhos que cruzam a área visível, em ordem
        local children = self.children
        local list, n = index:query(self.scrollX or 0, self.scrollY or 0, self.w, self.h)
        for k = 1, n do children[list[k]]:draw(r, cx, cy) end
    else
        for _, child in ipairs(self.children) do
            child:draw(r, cx, cy)
        end
    end
    if clipped then r:popClip() end
    -- `drawOver(r, gx, gy)` (opcional): desenha por cima dos filhos (ex.: borda coberta por eles)
    if self.drawOver and (not r or r:isVisible(gx, gy, self.w, self.h)) then
        if r then r:resetState() end
        self:drawOver(r, gx, gy)
    end
    if prevAlpha then r.alpha = prevAlpha end
end

return Element
