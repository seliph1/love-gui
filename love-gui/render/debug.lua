-- Debug mode: element outlines, coordinates, clipping, focus and the element under the cursor.
--
--   gui:setDebug(true)        -- turns the overlay on (Context:draw draws it last)
--   gui:setDebug({ bounds = true, clip = true, info = true, labels = false, stats = true })
--     stats: first line of the panel with FPS, frame time, Lua memory and allocation (render/stats.lua)
--   Debug.dump(gui)           -- tree as text (for logs and tests)
--   Debug.describe(el)        -- one line with type, name, local/global position, size and flags
--
--- Colors: gray = bounds; orange = effective clipping area of the element under the cursor;
--- yellow = element under the cursor; green = keyboard focus; magenta = mouse capture.
---Debug mode (overlay and tree description).
local Debug = {}

local COLORS = {
    bounds = { 0.5, 0.5, 0.5, 0.45 },
    hover = { 1, 0.9, 0.2, 1 },
    focus = { 0.2, 1, 0.3, 1 },
    capture = { 1, 0.2, 0.9, 1 },
    clip = { 1, 0.55, 0.1, 1 },
    panel = { 0, 0, 0, 0.8 },
    text = { 1, 1, 1, 1 },
}
Debug.COLORS = COLORS

local DEFAULTS = { bounds = true, clip = true, info = true, labels = false, stats = true }

--- true -> default options; table -> defaults + overrides; false/nil -> off.
---@param v boolean|table|nil
---@return table|nil
function Debug.options(v)
    if not v then return nil end
    local o = {}
    for k, d in pairs(DEFAULTS) do o[k] = d end
    if type(v) == "table" then for k, x in pairs(v) do o[k] = x end end
    return o
end

---------------------------------------------------------------------------
-- Text description
---------------------------------------------------------------------------

local function className(el)
    return el.styleName or "element" -- e.g.: "button"
end

local function label(el)
    local s = className(el)
    local n = el.name or el.title or el.text
    if type(n) == "string" and n ~= "" then s = s .. ":" .. n end
    return s
end
Debug.label = label

--- Effective clip of the element in global coordinates: intersection of the rectangles of the
--- ancestors with `clipChildren` (the element itself does not count: its clip applies
--- to the children). Returns x, y, w, h or nil if there is no clip.
---@param el GUI.Element
---@return number x  # nil if there is no clip
---@return number y
---@return number w
---@return number h
function Debug.effectiveClip(el)
    local x1, y1, x2, y2
    local p = el.parent
    while p do
        if p.clipChildren then
            local gx, gy = p:getGlobalPosition()
            local cx, cy, cw, ch = p:getClipRect()
            gx, gy = gx + cx, gy + cy
            if x1 then
                x1, y1 = math.max(x1, gx), math.max(y1, gy)
                x2, y2 = math.min(x2, gx + cw), math.min(y2, gy + ch)
            else
                x1, y1, x2, y2 = gx, gy, gx + cw, gy + ch
            end
        end
        p = p.parent
    end
    ---@diagnostic disable-next-line: return-type-mismatch
    if not x1 then return nil, nil, nil, nil end
    return x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1)
end

---@param el GUI.Element
---@return string
function Debug.describe(el)
    local gx, gy = el:getGlobalPosition()
    local flags = {}
    if not el.visible then flags[#flags + 1] = "hidden" end
    if not el:isEnabled() then flags[#flags + 1] = "disabled" end
    if el.focusable then flags[#flags + 1] = "focusable" end
    if el.clipChildren then flags[#flags + 1] = "clip" end
    if not el.hittable then flags[#flags + 1] = "no-mouse" end
    if el._layoutDirty then flags[#flags + 1] = "layout-dirty" end
    local s = ("%s local=(%g,%g) global=(%g,%g) size=%gx%g"):format(label(el), el.x, el.y, gx, gy, el.w, el.h)
    if #flags > 0 then s = s .. " [" .. table.concat(flags, ",") .. "]" end
    return s
end

--- Indented tree, one line per element. Marks focus (*), hover (>) and capture (#).
---Tree as text (for logs and tests).
---@param ctx GUI.Context
---@return string
function Debug.dump(ctx)
    local lines = {}
    local focused, hovered, captured = ctx.focus.focused, ctx.input.hovered, ctx.input.captured
    local function visit(el, depth)
        local mark = (el == focused and "*") or (el == captured and "#") or (el == hovered and ">") or " "
        lines[#lines + 1] = mark .. string.rep("  ", depth) .. Debug.describe(el)
        for _, c in ipairs(el.children) do visit(c, depth + 1) end
    end
    visit(ctx.root, 0)
    return table.concat(lines, "\n")
end

--- Cadeia raiz > ... > el.
---@param el GUI.Element
---@return string
function Debug.path(el)
    local parts = {}
    while el do
        table.insert(parts, 1, label(el))
        el = el.parent
    end
    return table.concat(parts, " > ")
end

---------------------------------------------------------------------------
-- Overlay
---------------------------------------------------------------------------

local function outline(r, el, ox, oy, o)
    if not el.visible then return end
    local gx, gy = ox + el.x, oy + el.y
    if o.bounds and el.w > 0 and el.h > 0 then
        r:border(gx, gy, el.w, el.h, COLORS.bounds, 1, 0)
        if o.labels and el.w > 40 and el.h > 12 then
            r:print(label(el), gx + 2, gy + 1, COLORS.bounds, r:getFont(12))
        end
    end
    -- Same rules as Element:draw: clipping, scroll offset and spatial index.
    local clipped = el.clipChildren
    if clipped then
        local cx, cy, cw, ch = el:getClipRect()
        if not r:pushClip(gx + cx, gy + cy, cw, ch) then
            r:popClip()
            return
        end
    end
    local sx = not el._fixedChildren and (el.scrollX or 0) or 0
    local sy = not el._fixedChildren and (el.scrollY or 0) or 0
    local cx, cy = gx - sx, gy - sy
    local children, index = el.children, el.childIndex
    if index and not el._layoutDirty then
        local list, n = index:query(sx, sy, el.w, el.h)
        for k = 1, n do outline(r, children[list[k]], cx, cy, o) end
    else
        for _, c in ipairs(children) do outline(r, c, cx, cy, o) end
    end
    if clipped then r:popClip() end
end

--- Draws the overlay using `r` (already inside begin/finish). Does not change the tree.
---@param ctx GUI.Context
---@param r GUI.Renderer
---@param o table
function Debug.draw(ctx, r, o)
    o = o or Debug.options(true)
    local root = ctx.root
    outline(r, root, 0, 0, o)

    local hovered, focused, captured = ctx.input.hovered, ctx.focus.focused, ctx.input.captured
    local function mark(el, color, width)
        if el and not el._destroyed and el:isShown() then
            local gx, gy, w, h = el:getGlobalBounds()
            r:border(gx, gy, w, h, color, width, 0)
        end
    end

    if o.clip and hovered then
        local cx, cy, cw, ch = Debug.effectiveClip(hovered)
        if cx and cw > 0 and ch > 0 then r:border(cx, cy, cw, ch, COLORS.clip, 2, 0) end
    end
    mark(hovered, COLORS.hover, 1)
    mark(focused, COLORS.focus, 2)
    mark(captured, COLORS.capture, 2)

    if o.info then
        local lines = {}
        local mx, my = ctx.input.mx, ctx.input.my
        if o.stats and ctx.debugStats then lines[#lines + 1] = ctx.debugStats:format() end
        lines[#lines + 1] = ("mouse: %s"):format(mx and ("%d,%d"):format(mx, my) or "-")
        if hovered and not hovered._destroyed then
            lines[#lines + 1] = "under cursor: " .. Debug.describe(hovered)
            local cx, cy, cw, ch = Debug.effectiveClip(hovered)
            lines[#lines + 1] = cx and ("clip: (%g,%g) %gx%g"):format(cx, cy, cw, ch) or "clip: none"
            lines[#lines + 1] = "path: " .. Debug.path(hovered)
        else
            lines[#lines + 1] = "under cursor: none"
        end
        lines[#lines + 1] = "focus: " .. (focused and label(focused) or "none")
            .. (ctx.focus.visible and " (visible)" or "")
        lines[#lines + 1] = "capture: " .. (captured and label(captured) or "none")

        local font = r:getFont(12)
        local lh = font:getHeight() + 2
        local w = 0
        for _, l in ipairs(lines) do w = math.max(w, font:getWidth(l)) end
        w = w + 8
        local h = #lines * lh + 6
        local x, y = 4, math.max(4, root.h - h - 4)
        r:rect(x, y, w, h, COLORS.panel, 0)
        for i, l in ipairs(lines) do
            r:print(l, x + 4, y + 3 + (i - 1) * lh, COLORS.text, font)
        end
    end
end

return Debug
