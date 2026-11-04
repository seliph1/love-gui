-- DPad: on-screen directional cross with 4 or 8 directions, like the pad of a retro console.
-- Press anywhere on it and slide the finger around: the direction follows the finger and the pad never needs a lift
-- to change direction. The middle (the deadzone) is neutral.
--
-- Props: directions (4 or 8, default 4), size (side in px, default 140), deadzone (0..1 fraction of the radius that is
-- neutral, default 0.2).
-- State: dir ("up", "down", "left", "right", plus "upleft", "upright", "downleft", "downright" with 8 directions, or nil
-- when neutral), vx, vy (-1, 0 or 1; y grows DOWN like the screen).
-- Events: "press", "change" and "release", all with `ev.dir`, `ev.vx`, `ev.vy`; "change" also has `ev.previous` (the
-- old direction, or nil). "change" fires every time the direction changes, including back to neutral.
-- API: getDirection(), getVector() -> vx, vy, isDown(name): true while that direction is held; a diagonal counts for
-- both of its parts ("upright" holds "up" and "right").
-- Style keys (optional): arm, armActive, arrow, arrowActive.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, atan2, deg = math.sqrt, math.atan2 or math.atan, math.deg
local floor = math.floor

-- Default colors and a scratch triangle (module-level: drawing allocates no tables).
local ARM, ARM_ACTIVE = { 1, 1, 1, 0.2 }, { 1, 1, 1, 0.55 }
local ARROW, ARROW_ACTIVE = { 1, 1, 1, 0.5 }, { 1, 1, 1, 0.95 }
local TRI = { 0, 0, 0, 0, 0, 0 }

-- Sector -> name, vx, vy. Sector 0 is "right" and they go clockwise (the screen's y axis points down).
local SECTORS4 = { [0] = { "right", 1, 0 }, { "down", 0, 1 }, { "left", -1, 0 }, { "up", 0, -1 } }
local SECTORS8 = {
    [0] = { "right", 1, 0 }, { "downright", 1, 1 }, { "down", 0, 1 }, { "downleft", -1, 1 },
    { "left", -1, 0 }, { "upleft", -1, -1 }, { "up", 0, -1 }, { "upright", 1, -1 },
}

---Properties of `GUI.DPad.new`.
---@class GUI.DPadProps : GUI.ElementProps
---@field directions? 4|8     # default 4
---@field size? number        # side in px (default 140)
---@field deadzone? number    # 0..1 neutral fraction of the radius (default 0.2)

---Directional pad. `"press"`, `"change"` and `"release"` events (`ev.dir`, `ev.vx`, `ev.vy`).
---@class GUI.DPad : GUI.TouchControl
---@field new fun(props?: GUI.DPadProps): GUI.DPad
---@field directions 4|8
---@field size number
---@field deadzone number
---@field dir string|nil
---@field vx integer
---@field vy integer
local DPad = TouchControl:extend()
DPad.styleName = "dpad"

function DPad:create(props)
    local el = TouchControl.create(self, props)
    el.directions = el.directions or 4
    assert(el.directions == 4 or el.directions == 8, "DPad: directions must be 4 or 8")
    el.size = el.size or 140
    el.deadzone = el.deadzone or 0.2
    el.dir, el.vx, el.vy = nil, 0, 0
    el.pressed = false
    return el
end

---@return number w
---@return number h
function DPad:measureSelf()
    return self.size, self.size
end

---@return string|nil
function DPad:getDirection()
    return self.dir
end

---@return integer vx
---@return integer vy
function DPad:getVector()
    return self.vx, self.vy
end

---@param name string  # "up", "down", "left", "right" (a diagonal holds both of its parts)
---@return boolean
function DPad:isDown(name)
    if name == "up" then return self.vy < 0
    elseif name == "down" then return self.vy > 0
    elseif name == "left" then return self.vx < 0
    elseif name == "right" then return self.vx > 0 end
    return self.dir == name
end

-- Direction under the local point: name, vx, vy (nil, 0, 0 in the neutral middle).
function DPad:_dirAt(lx, ly)
    local dx, dy = lx - self.w / 2, ly - self.h / 2
    local r = math.min(self.w, self.h) / 2
    if sqrt(dx * dx + dy * dy) < r * self.deadzone or (dx == 0 and dy == 0) then return nil, 0, 0 end
    local ang = deg(atan2(dy, dx)) -- 0 = right, 90 = down
    local entry
    if self.directions == 4 then
        entry = SECTORS4[floor(((ang + 45) % 360) / 90)]
    else
        entry = SECTORS8[floor(((ang + 22.5) % 360) / 45)]
    end
    return entry[1], entry[2], entry[3]
end

function DPad:_fields(previous)
    return { dir = self.dir, vx = self.vx, vy = self.vy, previous = previous }
end

function DPad:_track(lx, ly)
    local dir, vx, vy = self:_dirAt(lx, ly)
    if dir == self.dir then return end
    local previous = self.dir
    self.dir, self.vx, self.vy = dir, vx, vy
    self:emit("change", self:_fields(previous))
end

function DPad:onPointerDown(id, lx, ly)
    self.pressed = true
    self:emit("press", self:_fields())
    self:_track(lx, ly)
    return true
end

function DPad:onPointerMove(id, lx, ly)
    self:_track(lx, ly)
end

function DPad:onPointerUp()
    self.pressed = false
    local previous = self.dir
    if previous then
        self.dir, self.vx, self.vy = nil, 0, 0
        self:emit("change", self:_fields(previous))
    end
    self:emit("release", self:_fields())
end

-- A triangle pointing along (ux, uy) centered at (cx, cy), `s` px from the center to the tip.
local function arrow(r, cx, cy, ux, uy, s, color)
    local px, py = -uy, ux -- perpendicular
    TRI[1], TRI[2] = cx + ux * s, cy + uy * s
    TRI[3], TRI[4] = cx - ux * s * 0.5 + px * s * 0.8, cy - uy * s * 0.5 + py * s * 0.8
    TRI[5], TRI[6] = cx - ux * s * 0.5 - px * s * 0.8, cy - uy * s * 0.5 - py * s * 0.8
    r:polygon(TRI, color)
end

function DPad:drawSelf(r, x, y)
    local cx, cy = x + self.w / 2, y + self.h / 2
    local R = math.min(self.w, self.h) / 2
    local t = R * 0.62          -- thickness of the arms
    local vx, vy = self.vx, self.vy
    local arm, armOn = self:getStyle("arm", ARM), self:getStyle("armActive", ARM_ACTIVE)
    local arr, arrOn = self:getStyle("arrow", ARROW), self:getStyle("arrowActive", ARROW_ACTIVE)
    local rad = t * 0.3

    -- four arms that do not overlap (overlapping translucent bars would show a darker middle)
    r:rect(cx - t / 2, cy - t / 2, t, t, arm, rad)
    local up, down, left, right = vy < 0, vy > 0, vx < 0, vx > 0
    r:rect(cx - t / 2, cy - R, t, R - t / 2, up and armOn or arm, rad)
    r:rect(cx - t / 2, cy + t / 2, t, R - t / 2, down and armOn or arm, rad)
    r:rect(cx - R, cy - t / 2, R - t / 2, t, left and armOn or arm, rad)
    r:rect(cx + t / 2, cy - t / 2, R - t / 2, t, right and armOn or arm, rad)

    local a, s = R * 0.72, R * 0.17
    arrow(r, cx, cy - a, 0, -1, s, up and arrOn or arr)
    arrow(r, cx, cy + a, 0, 1, s, down and arrOn or arr)
    arrow(r, cx - a, cy, -1, 0, s, left and arrOn or arr)
    arrow(r, cx + a, cy, 1, 0, s, right and arrOn or arr)
end

return DPad
