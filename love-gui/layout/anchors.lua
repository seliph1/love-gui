-- Anchors: `child.layoutProps.anchors = { left, top, right, bottom }` fixes the distance (px)
-- from the child to the container's edges. With two opposite anchors (left+right / top+bottom) the child
-- stretches; with just one, it keeps its preferred size; with no anchor on an axis, the position does not change.
local prefix = (...):match("^(.*)%.[^.]+$")
local Layout = require(prefix .. ".base")
local Absolute = require(prefix .. ".absolute")
local C = require(prefix .. ".constraints")

---Fixes the distance from the children to the container's edges (`layoutProps.anchors`).
---@class GUI.Anchors : GUI.Absolute
---@field new fun(opts?: table): GUI.Anchors
local Anchors = Absolute:extend()

-- Resolves one axis: returns position and size.
local function axis(start, stop, size, pos, length)
    if start and stop then return start, length - start - stop end
    if stop then return length - stop - size, size end
    if start then return start, size end
    return pos, size
end

---@param container GUI.Element
function Anchors:apply(container)
    local pl, pt, pr, pb = Layout.boxInsets(container, self.padding)
    local cw, ch = container.w - pl - pr, container.h - pt - pb
    for _, el in ipairs(Layout.items(container)) do
        local a = el.layoutProps and el.layoutProps.anchors
        local pw, ph = el:getPreferredSize()
        if a then
            -- the child's margin pushes the element away from each declared anchor
            local ml, mt, mr, mb = Layout.margins(el, el.layoutProps)
            local al, at = a.left and a.left + ml, a.top and a.top + mt
            local ar, ab = a.right and a.right + mr, a.bottom and a.bottom + mb
            local x, w = axis(al, ar, pw, el.x - pl, cw)
            local y, h = axis(at, ab, ph, el.y - pt, ch)
            w, h = C.width(el, math.max(w, 0)), C.height(el, math.max(h, 0))
            if ar and not al then x = cw - ar - w end
            if ab and not at then y = ch - ab - h end
            Layout.place(el, pl + x, pt + y, w, h)
        elseif el:requestsLayoutSize() then
            el:_setBounds(el.x, el.y, pw, ph)
        end
    end
end

return Anchors
