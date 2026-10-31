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

--- Root of the navigation scope for the current focus `from` (may be nil).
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
        return target
    end
    return nil
end

return Navigation
