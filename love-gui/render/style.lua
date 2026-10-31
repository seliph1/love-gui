-- Resolução de estilo de um elemento.
--
-- Precedência (da maior para a menor), para a propriedade `prop` de um elemento:
--   1. `el.style[estado][prop]`  — variante de estado explícita da instância
--   2. `el.style[prop]`          — valor explícito da instância
--   3. tema, estilo `el.styleName` e seus `extends`, depois `default`; em cada um,
--      variante de estado antes do valor base
--   4. `fallback` passado por quem chama
-- Estados ativos, do mais ao menos prioritário: disabled, pressed, checked, focused, hover.
-- Um valor explícito de instância vence também as variantes de estado do tema
-- (para mudar só um estado, use `el.style.hover = { ... }`).
--
-- `el.styleName` costuma ser definido pela classe do widget ("button"); a instância pode
-- sobrescrevê-lo. Sem nome, vale `default`. O tema vem de `ctx.theme`.
local themeModule = (...):gsub("%.style$", ".theme")
local Theme = require(themeModule)

---Resolução de estilo de um elemento (instância > tema > fallback).
local Style = {}

local STATES = Theme.STATES

-- Preenche `list` com os estados ativos de `el` (por prioridade) e limpa as sobras de um
-- uso anterior, de `prev` entradas. Fontes: desativado (herdado), `el.pressed`, `el.checked`
-- (flags definidas pelo widget), foco e hover do contexto. Retorna `list`.
local function fillStates(list, prev, el, ctx)
    local n = 0
    ctx = ctx or el:getContext()
    if not el:isEnabled() then n = n + 1; list[n] = "disabled" end
    if el.pressed then n = n + 1; list[n] = "pressed" end
    if el.checked then n = n + 1; list[n] = "checked" end
    if ctx then
        if ctx.focus.focused == el then n = n + 1; list[n] = "focused" end
        if ctx.input.hovered == el then n = n + 1; list[n] = "hover" end
    end
    for i = n + 1, prev do list[i] = nil end
    return list, n
end

--- Lista dos estados ativos de `el`, por prioridade (tabela nova, pode ser guardada).
---@param el GUI.Element
---@param ctx GUI.Context|nil
---@return string[]
function Style.states(el, ctx)
    return (fillStates({}, 0, el, ctx))
end

-- Lista reaproveitada pelos caminhos internos (resolve/skin rodam várias vezes por elemento
-- por quadro). Só vale até a próxima chamada: nunca é guardada nem devolvida a quem chama.
local scratch, scratchN = {}, 0

local function scratchStates(el, ctx)
    local list, n = fillStates(scratch, scratchN, el, ctx)
    scratchN = n
    return list
end

--- Valor resolvido de `prop` para `el`. `fallback` é usado se ninguém define a propriedade.
---@param el GUI.Element
---@param prop string
---@param fallback? any
---@return any
function Style.resolve(el, prop, fallback)
    local ctx = el:getContext()
    local theme = ctx and ctx.theme
    local states = scratchStates(el, ctx)
    local own = el.style

    if own then
        for i = 1, #states do
            local variant = own[states[i]]
            local v = variant and variant[prop]
            if v ~= nil then return theme and theme:resolveValue(v) or v end
        end
        local v = own[prop]
        if v ~= nil then return theme and theme:resolveValue(v) or v end
    end

    if theme then
        local v = theme:get(el.styleName, prop, states)
        if v ~= nil then return v end
    end
    return fallback
end

--- A instância define o próprio fundo? É verdade quando `el.style.bg` (ou o `bg` da variante de um
--- estado ativo) existe e a instância não escolheu `skin`/`paint`. Nesse caso o `bg` explícito vence
--- a skin e o painter do tema no fundo do elemento (a precedência instância > tema vale também
--- para o tipo de desenho, não só para a cor). `bg = false` conta: pede um elemento sem fundo.
---@param el GUI.Element
---@return boolean
function Style.hasOwnBackground(el)
    local own = el.style
    if not own or own.skin ~= nil or own.paint ~= nil then return false end
    if own.bg ~= nil then return true end
    local states = scratchStates(el)
    for i = 1, #states do
        local variant = own[states[i]]
        if variant and variant.bg ~= nil then return true end
    end
    return false
end

--- NinePatch da skin do elemento para os estados atuais, ou nil. O nome da skin vem da
--- propriedade de estilo `prop` (padrão `skin`); partes extras de um widget (trilho, polegar,
--- seta...) usam outras propriedades, ex. `trackSkin`.
---@param el GUI.Element
---@param prop? string  # padrão "skin"
---@return GUI.NinePatch|nil
function Style.skin(el, prop)
    local ctx = el:getContext()
    local theme = ctx and ctx.theme
    if (prop == nil or prop == "skin") and Style.hasOwnBackground(el) then return nil end
    local name = Style.resolve(el, prop or "skin")
    if not (theme and name) then return nil end
    return theme:getSkin(name, scratchStates(el, ctx))
end

--- Desenha a skin `prop` esticada em (x, y, w, h). Retorna false se o tema não a define.
---@param el GUI.Element
---@param r GUI.Renderer
---@param prop string
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean drawn
function Style.drawSkin(el, r, prop, x, y, w, h)
    local patch = Style.skin(el, prop)
    if not patch then return false end
    r:ninePatch(patch, x, y, w, h)
    return true
end

--- Desenha a skin `prop` no tamanho original da imagem, centralizada em (x, y, w, h) (ícones).
--- Retorna false se o tema não a define.
---@param el GUI.Element
---@param r GUI.Renderer
---@param prop string
---@param x number
---@param y number
---@param w number
---@param h number
---@return boolean drawn
function Style.drawIcon(el, r, prop, x, y, w, h)
    local patch = Style.skin(el, prop)
    if not patch then return false end
    local iw, ih = patch.sourceWidth, patch.sourceHeight
    r:ninePatch(patch, x + math.floor((w - iw) / 2), y + math.floor((h - ih) / 2), iw, ih)
    return true
end

-- Estado passado aos painters: tabela reaproveitada (só vale durante a chamada).
local paintState = {}

--- Painters: funções que o tema põe no estilo para desenhar uma parte do widget no lugar do
--- desenho padrão (`paint` para o fundo, `arrowPaint`, `trackPaint`... para as partes, tal como as
--- skins `skin`/`arrowSkin`/...). Assinatura: `fn(el, r, x, y, w, h, st, info)`, em que `st` tem
--- os flags `disabled`, `pressed`, `checked`, `focused` e `hover` do elemento e `info` é uma tabela
--- opcional do widget com detalhes da parte (aba ativa, nó expandido...). Cores e medidas vêm de
--- `el:getStyle(...)`, como no desenho padrão. Retorna true se há painter e ele desenhou.
---@param el GUI.Element
---@param r GUI.Renderer
---@param prop string
---@param x number
---@param y number
---@param w number
---@param h number
---@param info? table
---@return boolean drawn
function Style.paint(el, r, prop, x, y, w, h, info)
    local fn = Style.resolve(el, prop)
    if type(fn) ~= "function" then return false end
    local st = paintState
    local ctx = el:getContext()
    st.disabled = not el:isEnabled()
    st.pressed = not not el.pressed
    st.checked = not not el.checked
    st.focused = not not (ctx and ctx.focus.focused == el)
    st.hover = not not (ctx and ctx.input.hovered == el)
    fn(el, r, x, y, w, h, st, info)
    return true
end

--- Fundo padrão do elemento em (x, y, w, h) (padrão: tamanho do elemento): o painter `paint` do
--- tema, se houver; senão a skin, se o estilo tiver uma; senão `bg` (omitido se false/nil) e a
--- borda (`borderWidth`/`borderColor`), com `radius`. Exceção: um `bg` explícito na instância
--- (`el.style.bg`, ver `Style.hasOwnBackground`) pula o painter e a skin do tema.
---@param el GUI.Element
---@param r GUI.Renderer
---@param x number
---@param y number
---@param w? number
---@param h? number
function Style.drawBackground(el, r, x, y, w, h)
    w, h = w or el.w, h or el.h
    if not Style.hasOwnBackground(el) and Style.paint(el, r, "paint", x, y, w, h) then return end
    local patch = Style.skin(el)
    if patch then
        r:ninePatch(patch, x, y, w, h)
        return
    end
    local radius = Style.resolve(el, "radius", 0)
    local bg = Style.resolve(el, "bg")
    if bg then r:rect(x, y, w, h, bg, radius) end
    local bw = Style.resolve(el, "borderWidth", 0)
    if bw > 0 then r:border(x, y, w, h, Style.resolve(el, "borderColor"), bw, radius) end
end

--- Espessura da moldura do elemento: a maior margem da skin (se houver) ou `borderWidth` (um tema
--- com painter declara aqui a largura da moldura que ele desenha).
--- Filhos que ficam junto à borda (barras de rolagem) devem se recuar por esse valor.
---@param el GUI.Element
---@return number
function Style.inset(el)
    local patch = Style.skin(el)
    if patch then return math.max(patch.left, patch.top, patch.right, patch.bottom) end
    return Style.resolve(el, "borderWidth", 0)
end

--- Só a borda (sem skin): usada por quem precisa redesenhá-la por cima dos filhos.
---@param el GUI.Element
---@param r GUI.Renderer
---@param x number
---@param y number
---@param w? number
---@param h? number
function Style.drawBorder(el, r, x, y, w, h)
    -- com painter, só o `borderPaint` (se houver) redesenha a moldura
    if Style.resolve(el, "paint") then
        Style.paint(el, r, "borderPaint", x, y, w or el.w, h or el.h)
        return
    end
    if Style.skin(el) then return end
    local bw = Style.resolve(el, "borderWidth", 0)
    if bw > 0 then
        r:border(x, y, w or el.w, h or el.h, Style.resolve(el, "borderColor"), bw, Style.resolve(el, "radius", 0))
    end
end

--- Fonte do elemento (`fontSize`/`fontPath` do estilo) a partir do cache do renderer.
---@param el GUI.Element
---@param r GUI.Renderer
---@return love.Font
function Style.font(el, r)
    return r:getFont(Style.resolve(el, "fontSize", 14), Style.resolve(el, "fontPath"))
end

Style.STATES = STATES

return Style
