-- TouchControls: transparent overlay that holds the on-screen game controls (joystick, buttons, look pad, ...).
--
-- It always fills its parent (add it to the context: `gui:add(TouchControls.new())`), keeps the controls anchored to the
-- corners of the screen as it resizes, keeps them out of the notch / rounded corners (safe area), and fades or hides
-- them all at once. The overlay itself takes no touches: only its children do, so the game under it still receives
-- the rest.
--
-- Props:
--   margin      distance from the screen edges used by `place` (default 24).
--   safeArea    keep the controls inside `love.window.getSafeArea()` (default true).
--   safeInsets  `{ left, top, right, bottom }` insets in px, used instead of the system safe area (tests, custom UIs).
--   opacity     0..1 for the whole overlay (the `Element` property; default 1).
--   fill        follow the size of the parent (default true).
-- API:
--   place(child, corner, offsetX?, offsetY?) -> child   adds `child` anchored to "bottomleft", "bottomright",
--                                                       "topleft" or "topright", `margin` (or the offsets) from the edges.
--                                                       Place sized controls; anchoring uses their own size.
--   show(), hide(), toggle()                            hide() lets go of any finger that is on a control.
--   setOpacity(o), refreshSafeArea()
-- For anything else, `add` the child with your own `layoutProps = { anchors = { ... } }`.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---Properties of `GUI.TouchControls.new`.
---@class GUI.TouchControlsProps : GUI.ElementProps
---@field margin? number
---@field safeArea? boolean
---@field safeInsets? { left: number, top: number, right: number, bottom: number }
---@field fill? boolean

---Overlay that anchors the touch controls to the screen corners.
---@class GUI.TouchControls : GUI.Widget
---@field new fun(props?: GUI.TouchControlsProps): GUI.TouchControls
---@field margin number
---@field safeArea boolean
---@field safeInsets table|nil
---@field fill boolean
local TouchControls = Widget:extend()

local CORNERS = {
    bottomleft = { "left", "bottom" },
    bottomright = { "right", "bottom" },
    topleft = { "left", "top" },
    topright = { "right", "top" },
}

function TouchControls:create(props)
    local el = Widget.create(self, props)
    el.margin = el.margin or 24
    if el.safeArea == nil then el.safeArea = true end
    if el.fill == nil then el.fill = true end
    if props == nil or props.hittable == nil then el.hittable = false end
    el.clipChildren = false
    el:setLayout("anchors")
    return el
end

-- System safe-area insets in UI units, or nil when the platform has no safe area.
function TouchControls:_systemInsets()
    local win, gfx = love and love.window, love and love.graphics
    if not (win and win.getSafeArea and gfx and gfx.getDimensions) then return nil end
    local sx, sy, sw, sh = win.getSafeArea()
    if not sx then return nil end
    local ww, wh = gfx.getDimensions()
    local ctx = self:getContext()
    local s = ctx and ctx.scale or 1
    return {
        left = sx / s, top = sy / s,
        right = (ww - (sx + sw)) / s, bottom = (wh - (sy + sh)) / s,
    }
end

--- Recomputes the safe-area padding (called on every layout; call it yourself after changing `safeInsets`).
function TouchControls:refreshSafeArea()
    local insets = self.safeInsets
    if not insets and self.safeArea then insets = self:_systemInsets() end
    self.padding = insets or 0
    self:invalidateLayout()
end

-- Follows the parent's size (the root does not relayout its children when the window is resized).
function TouchControls:_syncSize(direct)
    local p = self.parent
    if not (p and self.fill) or (self.w == p.w and self.h == p.h) then return end
    if direct then
        self.w, self.h, self._prefW, self._prefH = p.w, p.h, p.w, p.h
    else
        self:setSize(p.w, p.h)
    end
end

function TouchControls:applyLayout()
    self:_syncSize(true)
    local insets = self.safeInsets
    if not insets and self.safeArea then insets = self:_systemInsets() end
    self.padding = insets or 0
    Widget.applyLayout(self)
end

function TouchControls:updateSelf()
    self:_syncSize(false)
end

---@param child GUI.Element
---@param corner "bottomleft"|"bottomright"|"topleft"|"topright"
---@param offsetX? number  # default: `margin`
---@param offsetY? number  # default: `margin`
---@return GUI.Element child
function TouchControls:place(child, corner, offsetX, offsetY)
    local edges = CORNERS[corner]
    assert(edges, "TouchControls:place: unknown corner '" .. tostring(corner) .. "'")
    local anchors = {}
    anchors[edges[1]] = offsetX or self.margin
    anchors[edges[2]] = offsetY or self.margin
    child.layoutProps = child.layoutProps or {}
    child.layoutProps.anchors = anchors
    return self:add(child)
end

-- Lets go of every finger held on a descendant control.
function TouchControls:_cancelAll(el)
    for _, c in ipairs((el or self).children) do
        if c.cancel then c:cancel() end
        self:_cancelAll(c)
    end
end

function TouchControls:show()
    self:setVisible(true)
end

function TouchControls:hide()
    self:_cancelAll()
    self:setVisible(false)
end

function TouchControls:toggle()
    if self.visible then self:hide() else self:show() end
end

--- Opacity of the whole overlay, 0..1.
---@param o number
function TouchControls:setOpacity(o)
    self.opacity = math.min(math.max(o, 0), 1)
end

return TouchControls
