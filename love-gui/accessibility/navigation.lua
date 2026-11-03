-- Keyboard focus navigation (Tab / Shift+Tab).
--
-- Order: the tree's (depth-first, children in draw order), considering only
-- `focusable`, enabled and visible elements; `tabStop = false` excludes an element from the
-- Tab order (it is still focusable by click/code). Navigation is circular.
-- Scope: the nearest ancestor of the focused element with `focusScope = true` (windows
-- have it); with no focus, the active window; otherwise the root.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.accessibility$", "")
local Focus = require(base .. ".core.focus")

local Navigation = {}

local function collect(el, list)
    if not el.visible then return end
    if el.focusable and el.tabStop ~= false and Focus.canFocus(el) then list[#list + 1] = el end
    for _, child in ipairs(el.children) do collect(child, list) end
end

local function collectDirectional(el, list)
    if not el.visible then return end
    if el.focusable and Focus.canFocus(el) then list[#list + 1] = el end
    for _, child in ipairs(el.children) do collectDirectional(child, list) end
end

--- Root of the navigation scope for the current focus `from` (may be nil).
---@param ctx GUI.Context
---@param from GUI.Element|nil
---@return GUI.Element
function Navigation.scope(ctx, from)
    local wm = ctx.windowManager
    local modal = wm and wm:getModal()
    if modal and modal:isShown() then
        return modal
    end
    local el = from
    while el do
        if el.focusScope then return el end
        el = el.parent
    end
    if not from then
        local win = wm and wm.active
        if win and win:isShown() then return win end
    end
    return ctx.root
end

--- Elements navigable by Tab inside `scope`, in order.
---@param scope GUI.Element
---@return GUI.Element[]
function Navigation.order(scope)
    local list = {}
    collect(scope, list)
    return list
end

--- Moves focus to the next (or previous, if `backwards`) element. Returns the focused element or nil.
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
        Navigation.scrollIntoView(target)
        return target
    end
    return nil
end

--- Scrolls any scrollable ancestors so `el` is visible.
---@param el GUI.Element
function Navigation.scrollIntoView(el)
    local p = el.parent
    local target = el
    while p do
        if p.scrollIntoView then
            p:scrollIntoView(target)
        end
        target = p
        p = p.parent
    end
end

--- Moves focus in the given direction ("up", "down", "left", "right") from the currently focused
--- element using 2D spatial distance scoring.
---@param ctx GUI.Context
---@param dir "up"|"down"|"left"|"right"
---@return GUI.Element|nil focused
function Navigation.moveDirection(ctx, dir)
    local focus = ctx.focus
    local current = focus.focused
    local scope = Navigation.scope(ctx, current)
    local list = {}
    collectDirectional(scope, list)
    local n = #list
    if n == 0 then return nil end

    if not current then
        local first = list[1]
        if focus:set(first) then
            focus.visible = true
            Navigation.scrollIntoView(first)
            return first
        end
        return nil
    end

    local cx0, cy0 = current:getGlobalPosition()
    local cw0, ch0 = current.w, current.h
    local midX0, midY0 = cx0 + cw0 * 0.5, cy0 + ch0 * 0.5

    local best, bestScore = nil, math.huge

    for i = 1, n do
        local el = list[i]
        if el ~= current then
            local x, y = el:getGlobalPosition()
            local w, h = el.w, el.h
            local midX, midY = x + w * 0.5, y + h * 0.5

            local valid = false
            local pri, sec = 0, 0

            if dir == "right" then
                local dx = midX - midX0
                local dy = math.abs(midY - midY0)
                local overlap = math.max(0, math.min(cy0 + ch0, y + h) - math.max(cy0, y))
                if (dx > 0 or x >= cx0 + cw0 - 1) and (overlap > 0 or dy <= dx * 2.0) then
                    valid = true
                    pri = math.max(0, x - (cx0 + cw0))
                    if x < cx0 + cw0 then pri = math.max(1, dx) end
                    if overlap > 0 then
                        sec = dy * 0.25
                    else
                        local gapY = y > (cy0 + ch0) and (y - (cy0 + ch0)) or (cy0 - (y + h))
                        sec = gapY + dy * 0.5
                    end
                end
            elseif dir == "left" then
                local dx = midX0 - midX
                local dy = math.abs(midY - midY0)
                local overlap = math.max(0, math.min(cy0 + ch0, y + h) - math.max(cy0, y))
                if (dx > 0 or x + w <= cx0 + 1) and (overlap > 0 or dy <= dx * 2.0) then
                    valid = true
                    pri = math.max(0, cx0 - (x + w))
                    if x + w > cx0 then pri = math.max(1, dx) end
                    if overlap > 0 then
                        sec = dy * 0.25
                    else
                        local gapY = y > (cy0 + ch0) and (y - (cy0 + ch0)) or (cy0 - (y + h))
                        sec = gapY + dy * 0.5
                    end
                end
            elseif dir == "down" then
                local dy = midY - midY0
                local dx = math.abs(midX - midX0)
                local overlap = math.max(0, math.min(cx0 + cw0, x + w) - math.max(cx0, x))
                if (dy > 0 or y >= cy0 + ch0 - 1) and (overlap > 0 or dx <= dy * 2.0) then
                    valid = true
                    pri = math.max(0, y - (cy0 + ch0))
                    if y < cy0 + ch0 then pri = math.max(1, dy) end
                    if overlap > 0 then
                        sec = dx * 0.25
                    else
                        local gapX = x > (cx0 + cw0) and (x - (cx0 + cw0)) or (cx0 - (x + w))
                        sec = gapX + dx * 0.5
                    end
                end
            elseif dir == "up" then
                local dy = midY0 - midY
                local dx = math.abs(midX - midX0)
                local overlap = math.max(0, math.min(cx0 + cw0, x + w) - math.max(cx0, x))
                if (dy > 0 or y + h <= cy0 + 1) and (overlap > 0 or dx <= dy * 2.0) then
                    valid = true
                    pri = math.max(0, cy0 - (y + h))
                    if y + h > cy0 then pri = math.max(1, dy) end
                    if overlap > 0 then
                        sec = dx * 0.25
                    else
                        local gapX = x > (cx0 + cw0) and (x - (cx0 + cw0)) or (cx0 - (x + w))
                        sec = gapX + dx * 0.5
                    end
                end
            end

            if valid then
                local score = pri + 2.0 * sec
                if score < bestScore then
                    bestScore = score
                    best = el
                end
            end
        end
    end

    if best and focus:set(best) then
        focus.visible = true
        Navigation.scrollIntoView(best)
        return best
    end
    return nil
end

return Navigation
