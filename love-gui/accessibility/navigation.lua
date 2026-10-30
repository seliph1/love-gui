-- Navegação de foco por teclado (Tab / Shift+Tab).
--
-- Ordem: a da árvore (em profundidade, filhos na ordem de desenho), considerando só
-- elementos `focusable`, habilitados e visíveis; `tabStop = false` exclui um elemento da
-- ordem de Tab (ele continua focável por clique/código). A navegação é circular.
-- Escopo: o ancestral mais próximo do elemento focado com `focusScope = true` (janelas
-- têm); sem foco, a janela ativa; senão a raiz.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.accessibility$", "")
local Focus = require(base .. ".core.focus")

local Navigation = {}

local function collect(el, list)
    if not el.visible then return end
    if el.focusable and el.tabStop ~= false and Focus.canFocus(el) then list[#list + 1] = el end
    for _, child in ipairs(el.children) do collect(child, list) end
end

--- Raiz do escopo de navegação para o foco atual `from` (pode ser nil).
---@param ctx GUI.Context
---@param from GUI.Element|nil
---@return GUI.Element
function Navigation.scope(ctx, from)
    local el = from
    while el do
        if el.focusScope then return el end
        el = el.parent
    end
    if not from then
        local wm = ctx.windowManager
        local win = wm and wm.active
        if win and win:isShown() then return win end
    end
    return ctx.root
end

--- Elementos navegáveis por Tab dentro de `scope`, na ordem.
---@param scope GUI.Element
---@return GUI.Element[]
function Navigation.order(scope)
    local list = {}
    collect(scope, list)
    return list
end

--- Move o foco para o próximo (ou anterior, se `backwards`). Retorna o elemento focado ou nil.
---@param ctx GUI.Context
---@param backwards? boolean
---@return GUI.Element|nil focused
function Navigation.move(ctx, backwards)
    local focus = ctx.focus
    local list = Navigation.order(Navigation.scope(ctx, focus.focused))
    local n = #list
    if n == 0 then return nil end
    local index
    for i = 1, n do
        if list[i] == focus.focused then index = i break end
    end
    local target
    if not index then
        target = backwards and list[n] or list[1]
    else
        target = list[(index - 1 + (backwards and -1 or 1)) % n + 1]
    end
    if focus:set(target) then
        focus.visible = true
        return target
    end
    return nil
end

return Navigation
