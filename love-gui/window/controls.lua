-- Title bar buttons (close, minimize, maximize/restore) and resize grips.
-- The buttons are plain Buttons ("action" event) drawn with simple glyphs; the window wires them
-- to its operations. The grips are invisible elements over the window's edges and corners, which
-- makes hit-testing and mouse capture work without special handling in the core.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Button = require(base .. ".widgets.button")
local Style = require(base .. ".render.style")

local Controls = {}

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

-- Pixel-art icons ("X" = text color); themes can replace them with `glyphPaint`.
local GLYPHS = {
    close = {
        "XX....XX",
        "XXX..XXX",
        ".XXXXXX.",
        "..XXXX..",
        ".XXXXXX.",
        "XXX..XXX",
        "XX....XX",
    },
    minimize = { "XXXXXX", "XXXXXX" },
    maximize = {
        "XXXXXXXXX",
        "XXXXXXXXX",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "X.......X",
        "XXXXXXXXX",
    },
    restore = {
        "..XXXXXX",
        "..XXXXXX",
        "..X....X",
        "XXXXXX.X",
        "XXXXXX.X",
        "X....XXX",
        "X....X..",
        "X....X..",
        "XXXXXX..",
    },
}

local SKIN_PROPS = { close = "closeSkin", minimize = "minimizeSkin", maximize = "maximizeSkin", restore = "restoreSkin" }

-- kind: "close" | "minimize" | "maximize" | "restore"
local ControlButton = Button:extend()
ControlButton.defaultW, ControlButton.defaultH = 16, 14 -- the title bar positions and sizes them
ControlButton.styleName = "titlebarButton"

function ControlButton:create(props)
    local el = Button.create(self, props)
    el.focusable = false -- operated by the mouse only (keyboard: see docs/keyboard.md)
    return el
end

function ControlButton:drawSelf(r, x, y)
    -- `closeSkin`, `minimizeSkin`, `maximizeSkin`, `restoreSkin` (optional): the whole button is an image
    -- (normal/hover/pressed) at its original size
    local skinProp = SKIN_PROPS[self.kind]
    if skinProp and Style.drawIcon(self, r, skinProp, x, y, self.w, self.h) then return end
    Style.drawBackground(self, r, x, y)
    local fg = self:getStyle("fg")
    local w, h = self.w, self.h
    -- `glyphPaint` (optional, from the theme): button icon (kind = close/minimize/maximize/restore)
    if Style.paint(self, r, "glyphPaint", x, y, w, h) then return end
    local rows = GLYPHS[self.kind]
    if not rows then return end
    -- pixel art centered at integer coordinates (text or thin lines come out crooked/misaligned)
    local gx = x + math.floor((w - #rows[1]) / 2)
    local gy = y + math.floor((h - #rows) / 2)
    if self.kind == "minimize" then gy = y + h - 5 - math.floor((h - #rows) / 2) end -- the bar stays at the bottom
    if self.pressed then gx, gy = gx + 1, gy + 1 end
    r:mask(gx, gy, rows, fg)
end

Controls.Button = ControlButton

---------------------------------------------------------------------------
-- Resize grips
---------------------------------------------------------------------------

local CURSORS = {
    n = "sizens", s = "sizens", e = "sizewe", w = "sizewe",
    ne = "sizenesw", sw = "sizenesw", nw = "sizenwse", se = "sizenwse",
}

local function setCursor(name)
    if not (love and love.mouse and love.mouse.setCursor) then return end
    pcall(function()
        love.mouse.setCursor(name and love.mouse.getSystemCursor(name) or nil)
    end)
end

-- edge: "n", "s", "e", "w", "ne", "nw", "se" or "sw".
local Grip = Widget:extend()

function Grip:handleEvent(ev)
    local t, win = ev.type, self.window
    if not win then return end
    if t == "mousedown" and ev.button == 1 then
        self.resizing = true
        self:captureMouse()
        win:_beginResize(ev.x, ev.y)
        ev:stopPropagation() -- the window is activated by Window:_beginResize
    elseif t == "mousemove" and self.resizing then
        win:_resize(self.edge, ev.x, ev.y)
    elseif t == "mouseup" and ev.button == 1 and self.resizing then
        self.resizing = false
        self:releaseMouse()
        if not self:containsGlobalPoint(ev.x, ev.y) then setCursor(nil) end
    elseif t == "mouseenter" then
        setCursor(CURSORS[self.edge])
    elseif t == "mouseleave" and not self.resizing then
        setCursor(nil)
    end
end

function Grip:onDestroy()
    if self.resizing then setCursor(nil) end
end

Controls.Grip = Grip
Controls.EDGES = { "nw", "n", "ne", "w", "e", "sw", "s", "se" }

return Controls
