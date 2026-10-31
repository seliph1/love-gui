-- Tooltip: floating hint. Use: Tooltip.attach(target, "text" [, { delay = 0.5 }]).
-- Appears after `delay` seconds with the cursor over the target and disappears on leaving, clicking,
-- or when the target is hidden/destroyed. Lives as a child of the context root (drawn
-- last; works with the root in absolute layout, the default). Transparent to the mouse.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.Tooltip.new`.
---@class GUI.TooltipProps : GUI.ElementProps
---@field text? string
---@field delay? number               # seconds until it appears (default 0.5)
---@field target? GUI.Element

---Floating hint. Normally created with `Tooltip.attach`.
---@class GUI.Tooltip : GUI.Widget
---@field new fun(props?: GUI.TooltipProps): GUI.Tooltip
---@field text string
---@field delay number
---@field target GUI.Element|nil
local Tooltip = Widget:extend()
Tooltip.styleName = "tooltip"

local OFFSET_X, OFFSET_Y = 12, 18

function Tooltip:create(props)
    local el = Widget.create(self, props)
    el.hittable = false
    el.visible = false
    el.text = el.text or ""
    el.delay = el.delay or 0.5
    el._timer = nil -- remaining time until it appears; nil = not scheduled
    return el
end

function Tooltip:_fit()
    local pad = self:getStyle("padding", 6)
    local tw, th = self:measureText(self.text)
    self:setSize(tw + 2 * pad, th + pad)
end

--- Schedules display next to the cursor's global position (x, y).
---@param x number
---@param y number
function Tooltip:schedule(x, y)
    self._mx, self._my = x, y
    self._timer = self.delay
end

function Tooltip:hide()
    self._timer = nil
    self:setVisible(false)
end

function Tooltip:_show()
    local ctx = self:getContext()
    if not ctx then return end
    self:_fit()
    local root = ctx.root
    local x = math.min(self._mx + OFFSET_X, root.w - self.w)
    local y = self._my + OFFSET_Y
    if y + self.h > root.h then y = self._my - self.h - 4 end -- no room below: above
    self:setPosition(math.max(0, x), math.max(0, y))
    self:bringToFront()
    self:setVisible(true)
end

---@param dt number
function Tooltip:updateSelf(dt)
    local target = self.target
    if target then
        if target._destroyed then self:destroy(); return end
        if not target:isShown() then self:hide(); return end
    end
    local t = self._timer
    if t then
        t = t - dt
        if t <= 0 then
            self._timer = nil
            self:_show()
        else
            self._timer = t
        end
    end
end

function Tooltip:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    r:printIn(self.text, x + pad, y, self.w - 2 * pad, self.h, "left",
        self:getStyle("fg"), Style.font(self, r))
end

--- Associates a tooltip with `target`. Returns the Tooltip (to change `text`/`delay` later).
---@param target GUI.Element
---@param text string
---@param opts? { delay?: number }
---@return GUI.Tooltip
function Tooltip.attach(target, text, opts)
    local tip = Tooltip.new({ text = text, target = target, delay = opts and opts.delay })
    target:on("mouseenter", function(ev)
        local ctx = target:getContext()
        if not ctx or tip._destroyed then return end
        if tip.parent ~= ctx.root then ctx.root:add(tip) end
        tip:schedule(ev.x, ev.y)
    end)
    target:on("mousemove", function(ev)
        if tip._timer then tip._mx, tip._my = ev.x, ev.y end -- has not appeared yet: follows the cursor
    end)
    target:on("mouseleave", function() tip:hide() end)
    target:on("mousedown", function() tip:hide() end)
    return tip
end

return Tooltip
