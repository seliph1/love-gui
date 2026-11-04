--- Size limits (min/max) of elements, read from the element itself
--- (minW, maxW, minH, maxH). On conflict, the minimum wins over the maximum (as in CSS).
---Min/max size limits read from the element (`el.minW`...).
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
    return Constraints.clamp(w, el.minW, el.maxW)
end

---@param el GUI.Element
---@param h number
---@return number
function Constraints.height(el, h)
    return Constraints.clamp(h, el.minH, el.maxH)
end

return Constraints
