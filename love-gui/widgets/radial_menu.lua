-- RadialMenu: circular pie menu for rapid selection via mouse, gamepad analog stick, or keyboard.
--
-- Perfect for weapon/item wheels in games, quick action palettes, and contextual radial shortcuts.
-- Slices support icons, labels, colors, disabled states, and pop-out hover animations.
-- Props: items, innerRadius (default 36), outerRadius (default 115), startAngle (default -90),
-- sweep (default 360), sliceGap (default 2), deadzone, centerText, centerIcon, centerAction, closeOnSelect.
-- Methods: popup(gui, x, y), close(), selectItem(i), highlightItem(i), getSlice(i), getSliceUnder(lx, ly).
-- Events: "select" ({ item, index }), "change" ({ item, index }), "close".
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---@class GUI.RadialMenuItem
---@field id? string
---@field text? string
---@field icon? string
---@field iconSize? number
---@field color? GUI.Color
---@field enabled? boolean
---@field action? fun(item: GUI.RadialMenuItem, menu: GUI.RadialMenu)

---Properties of `GUI.RadialMenu.new`.
---@class GUI.RadialMenuProps : GUI.ElementProps
---@field items? GUI.RadialMenuItem[]
---@field innerRadius? number
---@field outerRadius? number
---@field startAngle? number            # degrees, clockwise (default -90 = 12 o'clock)
---@field sweep? number                 # degrees covered (default 360)
---@field sliceGap? number              # degrees gap between sectors (default 2)
---@field deadzone? number              # radius inside which no slice is selected (default innerRadius)
---@field centerText? string
---@field centerIcon? string
---@field centerAction? fun(menu: GUI.RadialMenu)
---@field closeOnSelect? boolean        # default true

---Circular pie menu. `"select"` and `"close"` events.
---@class GUI.RadialMenu : GUI.Widget
---@field new fun(props?: GUI.RadialMenuProps): GUI.RadialMenu
---@field items GUI.RadialMenuItem[]
---@field innerRadius number
---@field outerRadius number
---@field startAngle number
---@field sweep number
---@field sliceGap number
---@field deadzone number
---@field centerText string|nil
---@field centerIcon string|nil
---@field centerAction (fun(menu: GUI.RadialMenu))|nil
---@field closeOnSelect boolean
---@field highlight integer|nil
---@field isOpen boolean
---@field _holdDriven boolean|nil       # set by `GUI.RadialButton`: opened by a held finger, ignores stray mouse events
local RadialMenu = Widget:extend()
RadialMenu.styleName = "radialmenu"

local rad, deg = math.rad, math.deg
local cos, sin = math.cos, math.sin
local atan2 = math.atan2 or math.atan
local pi = math.pi

function RadialMenu:create(props)
    local el = Widget.create(self, props)
    el.items = el.items or {}
    el.innerRadius = el.innerRadius or 36
    el.outerRadius = el.outerRadius or 115
    el.startAngle = el.startAngle or -90
    el.sweep = math.min(math.max(el.sweep or 360, 10), 360)
    el.sliceGap = el.sliceGap or 2
    el.deadzone = el.deadzone or el.innerRadius
    el.closeOnSelect = el.closeOnSelect == nil or el.closeOnSelect
    el.focusable = true
    el.highlight = nil
    el.isOpen = false
    el._scale = 1
    el._stickLeftX = 0
    el._stickLeftY = 0
    el._stickRightX = 0
    el._stickRightY = 0

    local size = math.ceil(el.outerRadius * 2 + 16)
    if el.w == 0 then el.w = size end
    if el.h == 0 then el.h = size end
    return el
end

-- Angles in degrees of slice `i` of `n`: start and end (gap applied) and the middle. Returns numbers, not a table:
-- `drawSelf` asks for every slice on every frame.
function RadialMenu:_sliceAngles(i, n)
    local arc = self.sweep / n
    local baseA1 = self.startAngle + (i - 1) * arc
    local halfGap = math.min(self.sliceGap / 2, arc * 0.45)
    return baseA1 + halfGap, baseA1 + arc - halfGap, baseA1 + arc / 2
end

--- Returns geometric info for slice `i`: { a1, a2, midAngle, startAngle, endAngle }.
---@param i integer
---@return table
function RadialMenu:getSlice(i)
    local n = #self.items
    if n == 0 then return { a1 = 0, a2 = 0, midAngle = 0 } end
    local a1, a2, mid = self:_sliceAngles(i, n)
    return {
        a1 = rad(a1),
        a2 = rad(a2),
        midAngle = rad(mid),
        degA1 = a1,
        degA2 = a2,
        degMid = mid,
    }
end

--- Returns slice index under local point (lx, ly):
--- 1..#items for a sector, 0 for center hub, or nil if outside.
---@param lx number
---@param ly number
---@param anyDistance? boolean  # also match beyond the outer radius (hold-and-drag selection by direction)
---@return integer|nil
function RadialMenu:getSliceUnder(lx, ly, anyDistance)
    local n = #self.items
    if n == 0 then return nil end

    local cx, cy = self.w / 2, self.h / 2
    local dx, dy = lx - cx, ly - cy
    local dist = math.sqrt(dx * dx + dy * dy)

    if dist < self.innerRadius then
        return 0 -- center hub
    end
    if (not anyDistance and dist > (self.outerRadius + 8)) or dist < self.deadzone then
        return nil
    end

    local angleDeg = deg(atan2(dy, dx))
    local rel = (angleDeg - self.startAngle) % 360
    if rel <= self.sweep then
        local arc = self.sweep / n
        local idx = math.floor(rel / arc) + 1
        if idx >= 1 and idx <= n then
            return idx
        end
    end
    return nil
end

--- Sets current highlighted slice.
---@param i integer|nil
function RadialMenu:highlightItem(i)
    if i and i > 0 and self.items[i] and self.items[i].enabled == false then
        i = nil
    end
    if self.highlight == i then return end
    self.highlight = i
    local item = (i and i > 0) and self.items[i] or nil
    self:emit("change", { index = i, item = item })
end

--- Selects item `i`, executing its action and emitting "select".
---@param i integer
function RadialMenu:selectItem(i)
    if i == 0 then
        if self.centerAction then self.centerAction(self) end
        return
    end

    local item = self.items[i]
    if not item or item.enabled == false then return end

    if item.action then
        item.action(item, self)
    end
    self:emit("select", { item = item, index = i })

    if self.closeOnSelect then
        self:close()
    end
end

--- Activates the currently highlighted item (for gamepad/keyboard activation).
---@return boolean
function RadialMenu:activate()
    if self.highlight and self.highlight > 0 then
        self:selectItem(self.highlight)
        return true
    end
    return false
end

--- Steps highlight by `dir` (-1 or +1) over enabled items.
---@param dir integer
function RadialMenu:stepHighlight(dir)
    local n = #self.items
    if n == 0 then return end
    local cur = self.highlight or (dir > 0 and 0 or n + 1)
    for _ = 1, n do
        cur = cur + dir
        if cur < 1 then cur = n elseif cur > n then cur = 1 end
        if self.items[cur] and self.items[cur].enabled ~= false then
            self:highlightItem(cur)
            return
        end
    end
end

--- Closes the radial menu and removes modal backdrop if opened via `popup`.
function RadialMenu:close()
    if not self.isOpen and not self.parent then return end
    self.isOpen = false
    self:emit("close", { index = self.highlight })

    if self._backdrop then
        self._backdrop:removeFromParent()
        self._backdrop = nil
    end
    self:removeFromParent()
end

--- Opens the radial menu centered at global position (gx, gy).
---@param gui GUI.Context
---@param gx number
---@param gy number
---@return self
function RadialMenu:popup(gui, gx, gy)
    local root = gui.root
    local size = self.outerRadius * 2 + 16
    self:setSize(size, size)

    -- Clamp position so the circle stays within screen bounds
    local px = math.max(0, math.min(gx - size / 2, root.w - size))
    local py = math.max(0, math.min(gy - size / 2, root.h - size))
    self:setPosition(px, py)

    -- Modal transparent backdrop to capture outside clicks and esc
    local Element = require(base .. ".core.element")
    local backdrop = Element.new({
        x = 0, y = 0, w = root.w, h = root.h,
        hittable = true,
        workspace = self.workspace,
    })

    local menu = self
    function backdrop:handleEvent(ev)
        if menu._holdDriven then return end -- a RadialButton drives the menu; stray mouse events must not close it
        if ev.type == "mousedown" or ev.type == "mouseup" then
            menu:close()
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.type == "keydown" and ev.key == "escape" then
            menu:close()
            ev:stopPropagation()
            ev:preventDefault()
        end
    end

    root:add(backdrop)
    backdrop:add(self)
    self._backdrop = backdrop
    self.isOpen = true
    self:focus()

    -- Subtle open scale animation
    self._scale = 0.6
    self:animate({ _scale = 1 }, { duration = 0.12, easing = "quadOut" })

    return self
end

--- Static helper: creates and opens a RadialMenu immediately.
---@param gui GUI.Context
---@param items GUI.RadialMenuItem[]
---@param gx number
---@param gy number
---@param props? GUI.RadialMenuProps
---@return GUI.RadialMenu
function RadialMenu.show(gui, items, gx, gy, props)
    props = props or {}
    props.items = items
    local menu = RadialMenu.new(props)
    return menu:popup(gui, gx, gy)
end

function RadialMenu:handleEvent(ev)
    local t = ev.type

    -- Driven by a RadialButton (hold, drag, release): it selects through the touch/mouse it owns, so the mouse
    -- events the OS synthesizes from the same finger must not select or close the menu a second time.
    if self._holdDriven and t:sub(1, 5) == "mouse" then
        ev:stopPropagation()
        return
    end

    if t == "mousemove" then
        local idx = self:getSliceUnder(ev.lx, ev.ly)
        self:highlightItem(idx)
        ev:stopPropagation()

    elseif t == "mousedown" and ev.button == 1 then
        self._pressedInside = true
        local idx = self:getSliceUnder(ev.lx, ev.ly)
        if idx ~= nil then
            self:highlightItem(idx)
        end
        ev:stopPropagation()

    elseif t == "mouseup" and ev.button == 1 then
        local idx = self:getSliceUnder(ev.lx, ev.ly)
        if idx ~= nil then
            self:selectItem(idx)
        elseif not self._pressedInside then
            self:close()
        end
        self._pressedInside = false
        ev:stopPropagation()

    elseif t == "keydown" and ev.target == self then
        local n = #self.items
        if ev.key == "escape" then
            self:close()
            ev:preventDefault()
        elseif ev.key == "return" or ev.key == "space" or ev.key == "kpenter" then
            if self.highlight then
                self:selectItem(self.highlight)
                ev:preventDefault()
            end
        elseif ev.key == "up" or ev.key == "down" or ev.key == "left" or ev.key == "right" then
            -- Navigate to slice closest to arrow direction
            local targetAngle = -90
            if ev.key == "right" then targetAngle = 0
            elseif ev.key == "down" then targetAngle = 90
            elseif ev.key == "left" then targetAngle = 180 end

            local bestIdx, bestDiff = 1, 360
            for i = 1, n do
                local slice = self:getSlice(i)
                local diff = math.abs((slice.degMid - targetAngle + 180) % 360 - 180)
                if diff < bestDiff then
                    bestDiff = diff
                    bestIdx = i
                end
            end
            self:highlightItem(bestIdx)
            ev:preventDefault()
        else
            -- Check numeric keys 1..9
            local num = tonumber(ev.key)
            if num and num >= 1 and num <= n then
                self:selectItem(num)
                ev:preventDefault()
            end
        end

    elseif t == "gamepadaxis" then
        if ev.axis == "leftx" then self._stickLeftX = ev.value
        elseif ev.axis == "lefty" then self._stickLeftY = ev.value
        elseif ev.axis == "rightx" then self._stickRightX = ev.value
        elseif ev.axis == "righty" then self._stickRightY = ev.value
        end

        local sx, sy = self._stickLeftX or 0, self._stickLeftY or 0
        local mag = math.sqrt(sx * sx + sy * sy)
        if mag < 0.35 then
            sx, sy = self._stickRightX or 0, self._stickRightY or 0
            mag = math.sqrt(sx * sx + sy * sy)
        end

        if mag > 0.35 and #self.items > 0 then
            local stickDeg = deg(atan2(sy, sx))
            local rel = (stickDeg - self.startAngle) % 360
            local arc = self.sweep / #self.items
            local idx = math.floor(rel / arc) + 1
            if idx >= 1 and idx <= #self.items then
                self:highlightItem(idx)
            end
            ev:stopPropagation()
            ev:preventDefault()
        end

    elseif t == "gamepadpressed" then
        if ev.button == "a" or ev.button == "bottom" then
            self:activate()
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.button == "b" or ev.button == "back" or ev.button == "start" then
            self:close()
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.button == "leftshoulder" then
            self:stepHighlight(-1)
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.button == "rightshoulder" then
            self:stepHighlight(1)
            ev:stopPropagation()
            ev:preventDefault()
        elseif ev.button == "dpup" or ev.button == "dpdown" or ev.button == "dpleft" or ev.button == "dpright" then
            local targetAngle = -90
            if ev.button == "dpright" then targetAngle = 0
            elseif ev.button == "dpdown" then targetAngle = 90
            elseif ev.button == "dpleft" then targetAngle = 180 end

            local bestIdx, bestDiff = 1, 360
            for i = 1, #self.items do
                local slice = self:getSlice(i)
                local diff = math.abs((slice.degMid - targetAngle + 180) % 360 - 180)
                if diff < bestDiff then
                    bestDiff = diff
                    bestIdx = i
                end
            end
            self:highlightItem(bestIdx)
            ev:stopPropagation()
            ev:preventDefault()
        end
    end
end

-- Fills the shared buffer with the vertices of a donut / annulus sector and returns it. It is only valid until the
-- next call (the caller draws it at once): a new table per slice per frame was most of the menu's garbage.
local sectorBuf = {}
local function buildSectorPoints(cx, cy, rInner, rOuter, a1, a2)
    local points = sectorBuf
    local steps = math.max(6, math.ceil(math.abs(a2 - a1) / (pi / 16)))
    local n = 0

    -- Outer arc
    for k = 0, steps do
        local a = a1 + (a2 - a1) * (k / steps)
        points[n + 1] = cx + cos(a) * rOuter
        points[n + 2] = cy + sin(a) * rOuter
        n = n + 2
    end
    -- Inner arc in reverse
    for k = steps, 0, -1 do
        local a = a1 + (a2 - a1) * (k / steps)
        points[n + 1] = cx + cos(a) * rInner
        points[n + 2] = cy + sin(a) * rInner
        n = n + 2
    end
    for i = #points, n + 1, -1 do points[i] = nil end -- leftovers of a longer previous sector
    return points
end

-- Default colors (module-level: a fallback literal per `getStyle` call is garbage every frame).
local C_BORDER, C_SLICE, C_ACTIVE = { 0.35, 0.35, 0.4, 1 }, { 0.22, 0.24, 0.28, 0.95 }, { 0.25, 0.46, 0.85, 1 }
local C_CENTER, C_FG = { 0.16, 0.17, 0.20, 1 }, { 0.9, 0.9, 0.92, 1 }
local C_DISABLED_TEXT, C_DISABLED_ICON = { 0.5, 0.5, 0.5, 1 }, { 1, 1, 1, 0.4 }

function RadialMenu:drawSelf(r, x, y)
    local n = #self.items
    if n == 0 then return end

    local cx, cy = x + self.w / 2, y + self.h / 2
    local s = self._scale or 1

    local gfx = love and love.graphics
    if s ~= 1 and gfx and gfx.push then
        gfx.push()
        gfx.translate(cx, cy)
        gfx.scale(s, s)
        cx, cy = 0, 0
    end

    local rIn = self.innerRadius
    local rOut = self.outerRadius

    local colBorder = self:getStyle("border", C_BORDER)
    local colSlice = self:getStyle("slice", C_SLICE)
    local colActive = self:getStyle("sliceActive", C_ACTIVE)
    local colCenter = self:getStyle("centerBg", C_CENTER)
    local colFg = self:getStyle("text", C_FG)
    local font = Style.font(self, r)

    -- Draw sectors
    for i = 1, n do
        local item = self.items[i]
        local da1, da2, dmid = self:_sliceAngles(i, n)
        local isHov = (self.highlight == i)
        local enabled = item.enabled ~= false

        local curOut = isHov and (rOut + 4) or rOut
        local curIn = isHov and math.max(0, rIn - 2) or rIn

        local bg = item.color or (isHov and colActive or colSlice)
        if not enabled then
            local dim = self._dim
            if not dim then dim = {}; self._dim = dim end
            dim[1], dim[2], dim[3], dim[4] = bg[1] * 0.6, bg[2] * 0.6, bg[3] * 0.6, 0.5
            bg = dim
        end

        local pts = buildSectorPoints(cx, cy, curIn, curOut, rad(da1), rad(da2))
        if r.polygon then
            r:polygon(pts, bg)
            r:polygon(pts, colBorder, 1)
        end

        -- Midpoint for icon and text
        local midR = (curIn + curOut) / 2
        local midAngle = rad(dmid)
        local ix = cx + cos(midAngle) * midR
        local iy = cy + sin(midAngle) * midR

        local is = item.icon and Icons.size(item.icon) or 0
        if is > 0 and r.icon then
            is = item.iconSize or is
            r:icon(item.icon, ix - is / 2, iy - is / 2, is, not enabled and C_DISABLED_ICON or nil)
        elseif item.text and item.text ~= "" then
            local tw = font:getWidth(item.text)
            local th = font:getHeight()
            r:print(item.text, ix - tw / 2, iy - th / 2, enabled and colFg or C_DISABLED_TEXT, font)
        end
    end

    -- Center hub
    if r.circle then
        r:circle(cx, cy, rIn, colCenter)
        r:circle(cx, cy, rIn, colBorder, 1)
    end

    -- Center label/icon: shows hovered item's text, or centerText/centerIcon
    local centerText = self.centerText
    if self.highlight and self.highlight > 0 and self.items[self.highlight] then
        centerText = self.items[self.highlight].text or centerText
    end

    if centerText and centerText ~= "" then
        local tw = font:getWidth(centerText)
        local th = font:getHeight()
        r:print(centerText, cx - tw / 2, cy - th / 2, colFg, font)
    elseif self.centerIcon and r.icon then
        local cs = Icons.size(self.centerIcon) or 16
        r:icon(self.centerIcon, cx - cs / 2, cy - cs / 2, cs)
    end

    if s ~= 1 and gfx and gfx.pop then
        gfx.pop()
    end
end

return RadialMenu

