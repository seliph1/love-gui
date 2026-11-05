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
-- Icons: `icon` replaces the arrow triangles with an icon (a name from `render/icons.lua`) that is turned to point along each
-- key, so use one that points to the right (e.g. "flat-x:arrow_right"); `icons = { up = .., right = .., down = ..,
-- left = .. }` picks an icon per key instead (they stay upright; a missing key keeps the arrow); `iconSize` (px, default
-- 0.34 * the radius).
-- Look: neutral translucent white, independent of the theme: a round plate with four chamfered keys around a hub, like a
-- console d-pad. The held keys light up (both parts of a diagonal) and a dot on the hub points where the thumb is.
-- `style` keys (optional): plate, plateBorder, arm, armActive, armBorder, arrow, arrowActive, hub, thumb, outlineWidth.
local prefix = (...):match("^(.*)%.[^.]+$")
local TouchControl = require(prefix .. ".touch_control")

local sqrt, atan2, deg = math.sqrt, math.atan2 or math.atan, math.deg
local floor = math.floor

-- Default colors and scratch polygons (module-level: drawing allocates no tables).
local PLATE, PLATE_BORDER = { 1, 1, 1, 0.08 }, { 1, 1, 1, 0.3 }
local ARM, ARM_ACTIVE, ARM_BORDER = { 1, 1, 1, 0.2 }, { 0.3, 0.55, 1, 0.85 }, { 1, 1, 1, 0.38 }
local ARROW, ARROW_ACTIVE = { 1, 1, 1, 0.55 }, { 1, 1, 1, 1 }
local HUB, THUMB = { 1, 1, 1, 0.1 }, { 0.3, 0.55, 1, 1 }
local TRI = { 0, 0, 0, 0, 0, 0 }
local PIECE = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local OUTLINE = {}
for i = 1, 40 do OUTLINE[i] = 0 end
local DIRS = { 0, -1, 1, 0, 0, 1, -1, 0 }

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
---@field icon? string        # replaces the arrows; should point right, it is turned for each key
---@field icons? table<"up"|"right"|"down"|"left", string>  # one icon per key instead
---@field iconSize? number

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

-- The mark of a key: the icon of that key, the turned `icon`, or a triangle, pointing along (ux, uy) at (cx, cy).
-- `s` is the triangle's reach (center to tip); icons are `iconSide` px.
local function arrow(self, r, name, cx, cy, ux, uy, s, color, iconSide)
    local own = self.icons and self.icons[name]
    if own and self:drawIcon(r, own, cx, cy, iconSide, color) then return end
    if self.icon and self:drawIcon(r, self.icon, cx, cy, iconSide, color, atan2(uy, ux)) then return end
    local px, py = -uy, ux -- perpendicular
    TRI[1], TRI[2] = cx + ux * s, cy + uy * s
    TRI[3], TRI[4] = cx - ux * s * 0.5 + px * s * 0.8, cy - uy * s * 0.5 + py * s * 0.8
    TRI[5], TRI[6] = cx - ux * s * 0.5 - px * s * 0.8, cy - uy * s * 0.5 - py * s * 0.8
    r:polygon(TRI, color)
end

-- Vertex `i` of PIECE at `a` along (ux, uy) and `b` across it, from (cx, cy).
local function put(i, cx, cy, ux, uy, a, b)
    PIECE[i * 2 - 1] = cx + ux * a - uy * b
    PIECE[i * 2] = cy + uy * a + ux * b
end

-- Vertex `i` of OUTLINE at `a` along (ux, uy) and `b` across it, from (cx, cy).
local function putOutline(i, cx, cy, ux, uy, a, b)
    OUTLINE[i * 2 - 1] = cx + ux * a - uy * b
    OUTLINE[i * 2] = cy + uy * a + ux * b
end

-- Builds the continuous 20-vertex perimeter of the cross in clockwise order.
local function buildOutline(cx, cy, h, L, c)
    local idx = 1
    for d = 1, 8, 2 do
        local ux, uy = DIRS[d], DIRS[d + 1]
        putOutline(idx,     cx, cy, ux, uy, h, -h)
        putOutline(idx + 1, cx, cy, ux, uy, L - c, -h)
        putOutline(idx + 2, cx, cy, ux, uy, L, -h + c)
        putOutline(idx + 3, cx, cy, ux, uy, L, h - c)
        putOutline(idx + 4, cx, cy, ux, uy, L - c, h)
        idx = idx + 5
    end
end

-- One key: a convex piece from `h` to `L` along (ux, uy), `h` wide to each side, with the outer corners chamfered by `c`.
local function key(r, cx, cy, ux, uy, h, L, c, fill)
    put(1, cx, cy, ux, uy, h, -h)
    put(2, cx, cy, ux, uy, L - c, -h)
    put(3, cx, cy, ux, uy, L, -h + c)
    put(4, cx, cy, ux, uy, L, h - c)
    put(5, cx, cy, ux, uy, L - c, h)
    put(6, cx, cy, ux, uy, h, h)
    r:polygon(PIECE, fill)
end

function DPad:drawSelf(r, x, y)
    local cx, cy = x + self.w / 2, y + self.h / 2
    local R = math.min(self.w, self.h) / 2
    local vx, vy = self.vx, self.vy
    local bw = self:look("outlineWidth", 2) * 0.6

    -- plate
    r:circle(cx, cy, R, self:look("plate", PLATE))
    r:circle(cx, cy, R - 1, self:look("plateBorder", PLATE_BORDER), self:look("outlineWidth", 2))

    -- four keys around the hub; they do not overlap, so translucent colors stay even
    local h, L = R * 0.3, R * 0.86
    local c = h * 0.5
    local arm, armOn = self:look("arm", ARM), self:look("armActive", ARM_ACTIVE)
    local border = self:look("armBorder", ARM_BORDER)
    local up, down, left, right = vy < 0, vy > 0, vx < 0, vx > 0
    key(r, cx, cy, 0, -1, h, L, c, up and armOn or arm)
    key(r, cx, cy, 0, 1, h, L, c, down and armOn or arm)
    key(r, cx, cy, -1, 0, h, L, c, left and armOn or arm)
    key(r, cx, cy, 1, 0, h, L, c, right and armOn or arm)

    -- hub: the middle square with a round dimple; a dot shows where the thumb is
    r:rect(cx - h, cy - h, h * 2, h * 2, arm)

    -- single continuous outline around the entire cross contour
    buildOutline(cx, cy, h, L, c)
    r:polygon(OUTLINE, border, bw)

    r:circle(cx, cy, h * 0.62, self:look("hub", HUB))
    if vx ~= 0 or vy ~= 0 then
        local n = (vx ~= 0 and vy ~= 0) and 0.7071 or 1
        r:circle(cx + vx * n * h * 0.42, cy + vy * n * h * 0.42, h * 0.3, self:look("thumb", THUMB))
    end

    -- arrows in the middle of each key
    local a, s = (h + L) / 2, R * 0.12
    local arr, arrOn = self:look("arrow", ARROW), self:look("arrowActive", ARROW_ACTIVE)
    local side = self.iconSize or R * 0.34
    arrow(self, r, "up", cx, cy - a, 0, -1, s, up and arrOn or arr, side)
    arrow(self, r, "down", cx, cy + a, 0, 1, s, down and arrOn or arr, side)
    arrow(self, r, "left", cx - a, cy, -1, 0, s, left and arrOn or arr, side)
    arrow(self, r, "right", cx + a, cy, 1, 0, s, right and arrOn or arr, side)
end

return DPad
