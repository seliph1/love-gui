-- Style resolution of an element.
--
-- Precedence (highest to lowest), for the property `prop` of an element:
--   1. `el.style[state][prop]`  — explicit state variant of the instance
--   2. `el.style[prop]`          — explicit value of the instance
--   3. theme, style `el.styleName` and its `extends`, then `default`; in each one,
--      state variant before the base value
--   4. `fallback` passed by the caller
-- Active states, from highest to lowest priority: disabled, pressed, checked, focused, hover.
-- An explicit instance value also beats the theme's state variants
-- (to change just one state, use `el.style.hover = { ... }`).
--
-- `el.styleName` is usually set by the widget class ("button"); the instance may
-- override it. Without a name, `default` applies. The theme comes from `ctx.theme`.
local themeModule = (...):gsub("%.style$", ".theme")
local Theme = require(themeModule)

---Style resolution of an element (instance > theme > fallback).
local Style = {}

local STATES = Theme.STATES

-- Fills `list` with the active states of `el` (by priority) and clears the leftovers of a
-- previous use, of `prev` entries. Sources: disabled (inherited), `el.pressed`, `el.checked`
-- (flags set by the widget), focus and hover of the context. Returns `list`.
local function fillStates(list, prev, el, ctx)
    local n = 0
    ctx = ctx or el.ctx or el:getContext()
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

--- List of the active states of `el`, by priority (new table, may be kept).
---@param el GUI.Element
---@param ctx GUI.Context|nil
---@return string[]
function Style.states(el, ctx)
    return (fillStates({}, 0, el, ctx))
end

-- List reused by the internal paths (resolve/skin run several times per element
-- per frame). Only valid until the next call: never kept or returned to the caller.
local scratch, scratchN = {}, 0

local function scratchStates(el, ctx)
    local list, n = fillStates(scratch, scratchN, el, ctx)
    scratchN = n
    return list, n
end

local function resolveWith(el, theme, states, nstates, prop, fallback)
    local own = el.style
    if own then
        for i = 1, nstates do
            local variant = own[states[i]]
            local v = variant and variant[prop]
            if v ~= nil then return theme and theme:resolveValue(v) or v end
        end
        local v = own[prop]
        if v ~= nil then return theme and theme:resolveValue(v) or v end
    end
    if theme then
        local v = theme:get(el.styleName, prop, nstates > 0 and states or nil)
        if v ~= nil then return v end
    end
    return fallback
end

local function hasOwnBgWith(el, states, nstates)
    local own = el.style
    if not own or own.skin ~= nil or own.paint ~= nil then return false end
    if own.bg ~= nil then return true end
    for i = 1, nstates do
        local variant = own[states[i]]
        if variant and variant.bg ~= nil then return true end
    end
    return false
end

--- Resolved value of `prop` for `el`. `fallback` is used if nobody defines the property.
---@param el GUI.Element
---@param prop string
---@param fallback? any
---@return any
function Style.resolve(el, prop, fallback)
    local ctx = el.ctx or el:getContext()
    local theme = ctx and ctx.theme
    local states, nstates = scratchStates(el, ctx)
    return resolveWith(el, theme, states, nstates, prop, fallback)
end

--- Does the instance define its own background? True when `el.style.bg` (or the `bg` of the variant of an
--- active state) exists and the instance did not choose `skin`/`paint`. In that case the explicit `bg` beats
--- the theme's skin and painter for the element's background (the instance > theme precedence also applies
--- to the kind of drawing, not just the color). `bg = false` counts: it asks for an element with no background.
---@param el GUI.Element
---@return boolean
function Style.hasOwnBackground(el)
    local own = el.style
    if not own or own.skin ~= nil or own.paint ~= nil then return false end
    if own.bg ~= nil then return true end
    local states, nstates = scratchStates(el)
    return hasOwnBgWith(el, states, nstates)
end

--- NinePatch of the element's skin for the current states, or nil. The skin name comes from the
--- style property `prop` (default `skin`); extra parts of a widget (track, thumb,
--- arrow...) use other properties, e.g. `trackSkin`.
---@param el GUI.Element
---@param prop? string  # default "skin"
---@param customStates? string[]
---@return GUI.NinePatch|nil
function Style.skin(el, prop, customStates)
    local ctx = el.ctx or el:getContext()
    local theme = ctx and ctx.theme
    local states, nstates
    if customStates then
        states, nstates = customStates, #customStates
    else
        states, nstates = scratchStates(el, ctx)
    end
    if (prop == nil or prop == "skin") and hasOwnBgWith(el, states, nstates) then return nil end
    local name = resolveWith(el, theme, states, nstates, prop or "skin")
    if not (theme and name) then return nil end
    return theme:getSkin(name, states)
end

--- Draws the skin `prop` stretched to (x, y, w, h). Returns false if the theme does not define it.
---@param el GUI.Element
---@param r GUI.Renderer
---@param prop string
---@param x number
---@param y number
---@param w number
---@param h number
---@param customStates? string[]
---@return boolean drawn
function Style.drawSkin(el, r, prop, x, y, w, h, customStates)
    local patch = Style.skin(el, prop, customStates)
    if not patch then return false end
    r:ninePatch(patch, x, y, w, h)
    return true
end

--- Draws the skin `prop` at the image's original size, centered in (x, y, w, h) (icons).
--- Returns false if the theme does not define it.
---@param el GUI.Element
---@param r GUI.Renderer
---@param prop string
---@param x number
---@param y number
---@param w number
---@param h number
---@param customStates? string[]
---@return boolean drawn
function Style.drawIcon(el, r, prop, x, y, w, h, customStates)
    local patch = Style.skin(el, prop, customStates)
    if not patch then return false end
    local iw, ih = patch.sourceWidth, patch.sourceHeight
    r:ninePatch(patch, x + math.floor((w - iw) / 2), y + math.floor((h - ih) / 2), iw, ih)
    return true
end

-- State passed to the painters: a reused table (only valid during the call).
local paintState = {}

--- Painters: functions the theme puts in the style to draw a part of the widget in place of the
--- default drawing (`paint` for the background, `arrowPaint`, `trackPaint`... for the parts, just like the
--- skins `skin`/`arrowSkin`/...). Signature: `fn(el, r, x, y, w, h, st, info)`, where `st` has
--- the flags `disabled`, `pressed`, `checked`, `focused` and `hover` of the element and `info` is an optional
--- table from the widget with details of the part (active tab, expanded node...). Colors and measures come from
--- `el:getStyle(...)`, as in the default drawing. Returns true if there is a painter and it drew.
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
    local ctx = el.ctx or el:getContext()
    local enabled = el:isEnabled()
    st.disabled = not enabled
    st.pressed = enabled and not not el.pressed
    st.checked = not not el.checked
    st.focused = enabled and not not (ctx and ctx.focus.focused == el)
    st.hover = enabled and not not (ctx and ctx.input.hovered == el)
    fn(el, r, x, y, w, h, st, info)
    return true
end

--- Default background of the element at (x, y, w, h) (default: the element's size): the theme's `paint`
--- painter, if any; otherwise the skin, if the style has one; otherwise `bg` (omitted if false/nil) and the
--- border (`borderWidth`/`borderColor`), with `radius`. Exception: an explicit `bg` on the instance
--- (`el.style.bg`, see `Style.hasOwnBackground`) skips the theme's painter and skin.
---@param el GUI.Element
---@param r GUI.Renderer
---@param x number
---@param y number
---@param w? number
---@param h? number
function Style.drawBackground(el, r, x, y, w, h)
    w, h = w or el.w, h or el.h
    local ctx = el.ctx or el:getContext()
    local theme = ctx and ctx.theme
    local states, nstates = scratchStates(el, ctx)
    local enabled = nstates == 0 or states[1] ~= "disabled"
    if not hasOwnBgWith(el, states, nstates) then
        local fn = resolveWith(el, theme, states, nstates, "paint")
        if type(fn) == "function" then
            local st = paintState
            st.disabled = not enabled
            st.pressed = enabled and not not el.pressed
            st.checked = not not el.checked
            st.focused = enabled and not not (ctx and ctx.focus.focused == el)
            st.hover = enabled and not not (ctx and ctx.input.hovered == el)
            fn(el, r, x, y, w, h, st)
            return enabled, states, nstates, theme
        end
        local skinName = resolveWith(el, theme, states, nstates, "skin")
        if theme and skinName then
            local patch = theme:getSkin(skinName, states)
            if patch then
                r:ninePatch(patch, x, y, w, h)
                return enabled, states, nstates, theme
            end
        end
    end
    local radius = resolveWith(el, theme, states, nstates, "radius", 0)
    local bg = resolveWith(el, theme, states, nstates, "bg")
    if bg then r:rect(x, y, w, h, bg, radius) end
    local bw = resolveWith(el, theme, states, nstates, "borderWidth", 0)
    if bw > 0 then r:border(x, y, w, h, resolveWith(el, theme, states, nstates, "borderColor"), bw, radius) end
    return enabled, states, nstates, theme
end

Style.resolveWith = resolveWith

--- Thickness of the element's frame: the largest margin of the skin (if any) or `borderWidth` (a theme
--- with a painter declares here the width of the frame it draws).
--- Children that sit against the border (scrollbars) should inset themselves by this value.
---@param el GUI.Element
---@return number
function Style.inset(el)
    local patch = Style.skin(el)
    if patch then return math.max(patch.left, patch.top, patch.right, patch.bottom) end
    return Style.resolve(el, "borderWidth", 0)
end

--- Border only (no skin): used by those who need to redraw it over the children.
---@param el GUI.Element
---@param r GUI.Renderer
---@param x number
---@param y number
---@param w? number
---@param h? number
function Style.drawBorder(el, r, x, y, w, h)
    local ctx = el.ctx or el:getContext()
    local theme = ctx and ctx.theme
    local states, nstates = scratchStates(el, ctx)
    -- with a painter, only `borderPaint` (if any) redraws the frame
    if resolveWith(el, theme, states, nstates, "paint") then
        Style.paint(el, r, "borderPaint", x, y, w or el.w, h or el.h)
        return
    end
    if not hasOwnBgWith(el, states, nstates) then
        local skinName = resolveWith(el, theme, states, nstates, "skin")
        if theme and skinName and theme:getSkin(skinName, states) then return end
    end
    local bw = resolveWith(el, theme, states, nstates, "borderWidth", 0)
    if bw > 0 then
        r:border(x, y, w or el.w, h or el.h, resolveWith(el, theme, states, nstates, "borderColor"), bw,
            resolveWith(el, theme, states, nstates, "radius", 0))
    end
end

--- Font of the element (style `fontSize`/`fontPath`/`fontFallbacks`) from the renderer's cache.
---@param el GUI.Element
---@param r GUI.Renderer
---@param states? string[]
---@param nstates? integer
---@param theme? GUI.Theme
---@return love.Font
function Style.font(el, r, states, nstates, theme)
    if not states then
        local ctx = el.ctx or el:getContext()
        theme = ctx and ctx.theme
        states, nstates = scratchStates(el, ctx)
    end
    local own = el.style
    if not own and (nstates == 0 or nstates == 1) and theme and r then
        local tf = r._themeFonts
        if not tf then
            tf = setmetatable({}, { __mode = "k" })
            r._themeFonts = tf
        end
        local byTheme = tf[theme]
        if not byTheme then
            byTheme = {}
            tf[theme] = byTheme
        end
        local stKey = nstates == 0 and "" or states[1]
        local byState = byTheme[stKey]
        if not byState then
            byState = {}
            byTheme[stKey] = byState
        end
        local sKey = el.styleName or "default"
        local cached = byState[sKey]
        if cached then return cached end
        local size = resolveWith(el, theme, states, nstates, "fontSize", 14)
        local path = resolveWith(el, theme, states, nstates, "fontPath")
        local fallbacks = resolveWith(el, theme, states, nstates, "fontFallbacks")
        if fallbacks == nil then
            fallbacks = resolveWith(el, theme, states, nstates, "fallbackFonts")
        end
        local font = r:getFont(size, path, fallbacks)
        byState[sKey] = font
        return font
    end
    local size = resolveWith(el, theme, states, nstates, "fontSize", 14)
    local path = resolveWith(el, theme, states, nstates, "fontPath")
    local fallbacks = resolveWith(el, theme, states, nstates, "fontFallbacks")
    if fallbacks == nil then
        fallbacks = resolveWith(el, theme, states, nstates, "fallbackFonts")
    end
    return r:getFont(size, path, fallbacks)
end

Style.STATES = STATES

return Style
