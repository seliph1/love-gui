-- Multi-touch and gesture manager.
--
-- Tracks simultaneous touches, dispatches touch events ("touchpressed", "touchmoved", "touchreleased")
-- and synthesizes multi-touch gestures such as pinch-to-zoom ("pinchstart", "pinch", "pinchend").
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")

---@class GUI.TouchState
---@field id any
---@field x number
---@field y number
---@field prevX number
---@field prevY number
---@field startX number
---@field startY number
---@field startTime number
---@field target GUI.Element

---@class GUI.TouchManager
---@field ctx GUI.Context
---@field touches table<any, GUI.TouchState>
---@field order any[]
---@field count integer
local TouchManager = {}
TouchManager.__index = TouchManager

---@param ctx GUI.Context
---@return GUI.TouchManager
function TouchManager.new(ctx)
    return setmetatable({
        ctx = ctx,
        touches = {},
        order = {},
        count = 0,
        _pinchActive = false,
        _pinchTarget = nil,
        _pinchStartDist = 0,
        _pinchLastDist = 0,
        _pinchLastCx = 0,
        _pinchLastCy = 0,
    }, TouchManager)
end

local function getTime()
    return love and love.timer and love.timer.getTime() or 0
end

local function commonAncestor(a, b)
    if not a or not b then return a or b end
    local seen = {}
    local cur = a
    while cur do
        seen[cur] = true
        cur = cur.parent
    end
    cur = b
    while cur do
        if seen[cur] then return cur end
        cur = cur.parent
    end
    return a
end

local function dist(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    return math.sqrt(dx * dx + dy * dy)
end

--- Updates touch state per frame if needed.
---@param dt number
function TouchManager:update(dt)
    -- Reserved for any time-based touch detection (e.g. long press)
end

---@param id any
---@param x number
---@param y number
---@param dx number
---@param dy number
---@param pressure? number
---@return boolean consumed
function TouchManager:touchpressed(id, x, y, dx, dy, pressure)
    local h = self.ctx:hitTest(x, y) or self.ctx.root
    local t = {
        id = id,
        x = x,
        y = y,
        prevX = x,
        prevY = y,
        startX = x,
        startY = y,
        startTime = getTime(),
        target = h,
    }
    self.touches[id] = t
    self.order[#self.order + 1] = id
    self.count = self.count + 1

    local ev = Events.emit("touchpressed", h, {
        id = id,
        x = x,
        y = y,
        dx = dx,
        dy = dy,
        pressure = pressure,
    })

    if self.count >= 2 and not self._pinchActive then
        local t1 = self.touches[self.order[1]]
        local t2 = self.touches[self.order[2]]
        if t1 and t2 then
            local d = dist(t1.x, t1.y, t2.x, t2.y)
            local cx, cy = (t1.x + t2.x) * 0.5, (t1.y + t2.y) * 0.5
            local target = commonAncestor(t1.target, t2.target)
            self._pinchActive = true
            self._pinchTarget = target
            self._pinchStartDist = math.max(1, d)
            self._pinchLastDist = math.max(1, d)
            self._pinchLastCx = cx
            self._pinchLastCy = cy

            Events.emit("pinchstart", target, {
                dist = d,
                cx = cx,
                cy = cy,
            })
        end
    end

    return ev.stopped or ev.defaultPrevented or (h ~= self.ctx.root)
end

---@param id any
---@param x number
---@param y number
---@param dx number
---@param dy number
---@param pressure? number
---@return boolean consumed
function TouchManager:touchmoved(id, x, y, dx, dy, pressure)
    local t = self.touches[id]
    if not t then return false end

    t.prevX, t.prevY = t.x, t.y
    t.x, t.y = x, y

    local target = t.target
    local ev = Events.emit("touchmoved", target, {
        id = id,
        x = x,
        y = y,
        dx = dx,
        dy = dy,
        pressure = pressure,
    })

    if self._pinchActive and self.count >= 2 then
        local t1 = self.touches[self.order[1]]
        local t2 = self.touches[self.order[2]]
        if t1 and t2 then
            local d = math.max(1, dist(t1.x, t1.y, t2.x, t2.y))
            local cx, cy = (t1.x + t2.x) * 0.5, (t1.y + t2.y) * 0.5
            local scale = d / self._pinchLastDist
            local factor = d / self._pinchStartDist
            local panX = cx - self._pinchLastCx
            local panY = cy - self._pinchLastCy

            self._pinchLastDist = d
            self._pinchLastCx = cx
            self._pinchLastCy = cy

            Events.emit("pinch", self._pinchTarget, {
                scale = scale,
                factor = factor,
                dist = d,
                cx = cx,
                cy = cy,
                dx = panX,
                dy = panY,
            })
        end
    end

    return ev.stopped or ev.defaultPrevented or false
end

---@param id any
---@param x number
---@param y number
---@param dx number
---@param dy number
---@param pressure? number
---@return boolean consumed
function TouchManager:touchreleased(id, x, y, dx, dy, pressure)
    local t = self.touches[id]
    if not t then return false end

    local target = t.target
    local ev = Events.emit("touchreleased", target, {
        id = id,
        x = x,
        y = y,
        dx = dx,
        dy = dy,
        pressure = pressure,
    })

    self.touches[id] = nil
    for i, tid in ipairs(self.order) do
        if tid == id then
            table.remove(self.order, i)
            break
        end
    end
    self.count = math.max(0, self.count - 1)

    if self._pinchActive and self.count < 2 then
        Events.emit("pinchend", self._pinchTarget, {
            cx = self._pinchLastCx,
            cy = self._pinchLastCy,
        })
        self._pinchActive = false
        self._pinchTarget = nil
    end

    return ev.stopped or ev.defaultPrevented or false
end

return TouchManager

