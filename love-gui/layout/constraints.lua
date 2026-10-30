--- Limites de tamanho (min/max) dos elementos, lidos de `el.layoutProps`
--- (minW, maxW, minH, maxH). Em conflito, o mínimo vence o máximo (como no CSS).
---Limites min/max de tamanho lidos de `el.layoutProps`.
local Constraints = {}

---@param v number
---@param min? number
---@param max? number
---@return number
function Constraints.clamp(v, min, max)
    if max and v > max then v = max end
    if min and v < min then v = min end
    return v
end

---@param el GUI.Element
---@param w number
---@return number
function Constraints.width(el, w)
    local lp = el.layoutProps
    if not lp then return w end
    return Constraints.clamp(w, lp.minW, lp.maxW)
end

---@param el GUI.Element
---@param h number
---@return number
function Constraints.height(el, h)
    local lp = el.layoutProps
    if not lp then return h end
    return Constraints.clamp(h, lp.minH, lp.maxH)
end

return Constraints
