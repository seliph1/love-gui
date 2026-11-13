-- Title bar of a window: draws the title (or the tab bar when multiple windows are grouped in a
-- DockNode) and moves/docks/undocks the window when dragged (left button).
-- Dragging uses mouse capture and a fixed offset between the cursor and the window (no jumps).
-- Double click toggles maximize/restore. `checked` marks the active window (the "checked" state
-- of the "titlebar" style). The control buttons are children of the bar.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.window$", "")
local Widget = require(base .. ".widgets.widget")
local Style = require(base .. ".render.style")
local Dock = require(prefix .. ".dock")

local Titlebar = Widget:extend()
Titlebar.styleName = "titlebar"

local TEAROFF_THRESHOLD = 14 -- vertical distance in px to tear a tab off into a floating window
local UNDOCK_THRESHOLD = 6   -- drag distance in px to undock a single edge-docked window

local DEFAULT_ACCENT = { 0.25, 0.46, 0.85, 1 }
local DEFAULT_FG = { 0.92, 0.94, 0.96, 1 }
local DEFAULT_BORDER = { 0.3, 0.32, 0.36, 1 }
local TAB_ACTIVE_BG = { 1, 1, 1, 0.08 }
local TAB_HOVER_BG = { 1, 1, 1, 0.04 }
local TAB_INACTIVE_BG = { 0, 0, 0, 0.16 }
local CLOSE_HOVER_BG = { 0.85, 0.25, 0.25, 0.75 }
local fallbackMuted = { 0, 0, 0, 0.85 }

function Titlebar:_rightLimit()
    local right = self.w
    for _, c in ipairs(self.children) do
        if c.visible and c.x < right then right = c.x end
    end
    return right
end

-- Computes tab rectangles in local Titlebar coordinates when the window is in a multi-window DockNode.
function Titlebar:_tabSpans()
    local win = self.window
    local node = win and win._dockNode
    if not node or #node.windows <= 1 then return nil end

    local avail = math.max(0, self:_rightLimit() - 4)
    local n = #node.windows
    local raw = self._rawTabW
    if not raw then raw = {}; self._rawTabW = raw end
    local total = 0
    for i, w in ipairs(node.windows) do
        local tw = self:measureText(w.title or "") + 20 + (w.closable and 14 or 0)
        tw = math.max(54, math.min(160, tw))
        raw[i] = tw
        total = total + tw
    end

    local scale = (total > avail and total > 0) and (avail / total) or 1
    local spans = self._tabSpansBuf
    if not spans then spans = {}; self._tabSpansBuf = spans end
    local x = 2
    for i, w in ipairs(node.windows) do
        local sw = math.max(28, math.floor(raw[i] * scale))
        if i == n and total > avail then
            sw = math.max(28, avail - x + 2)
        end
        local s = spans[i]
        if not s then s = {}; spans[i] = s end
        s.index = i
        s.win = w
        s.x = x
        s.w = sw
        s.closeX = w.closable and (x + sw - 15) or nil
        x = x + sw
    end
    for i = n + 1, #spans do spans[i] = nil end
    return spans
end

function Titlebar:_startTearOff(win, ev)
    local m = win:getManager()
    local mx, my = 0, 0
    if m then mx, my = m:getGlobalPosition() end
    local nw = (win._dockNormal and win._dockNormal.w) or math.min(math.max(win.w, 180), 340)
    local grabX = math.floor(nw * 0.4)
    local grabY = math.floor(self.h * 0.5)
    win:undock(ev.x - mx - grabX, ev.y - my - grabY)
    local tb = win.titlebar
    tb._grabX, tb._grabY = grabX, grabY
    tb.dragging = true
    tb:captureMouse()
    if m and m.docking and win.dockable ~= false then
        m._draggingWindow = win
        m._dockZone = Dock.detectDropZone(m, win, ev.x, ev.y)
    end
end

function Titlebar:handleEvent(ev)
    local t, win = ev.type, self.window
    if not win then return end
    local node = win._dockNode
    local multiTab = node and #node.windows > 1

    if t == "mouseleave" then
        self._hoverTab = nil
        self._hoverClose = nil
    elseif t == "mousemove" and not self.dragging and not self._tabDrag and not self._undockDrag then
        if multiTab then
            local gx, _ = self:getGlobalPosition()
            local lx = ev.x - gx
            local spans = self:_tabSpans()
            self._hoverTab, self._hoverClose = nil, nil
            if spans then
                for _, s in ipairs(spans) do
                    if lx >= s.x and lx < s.x + s.w then
                        self._hoverTab = s.index
                        if s.closeX and lx >= s.closeX and lx <= s.x + s.w - 2 then
                            self._hoverClose = s.index
                        end
                        break
                    end
                end
            end
        end
    end

    if t == "mousedown" and ev.button == 2 and multiTab and ev.target == self then
        local gx, _ = self:getGlobalPosition()
        local lx = ev.x - gx
        local spans = self:_tabSpans()
        if spans then
            for _, s in ipairs(spans) do
                if lx >= s.x and lx < s.x + s.w and s.win.closable then
                    s.win:close()
                    return
                end
            end
        end
    elseif t == "mousedown" and ev.button == 1 and ev.target == self then
        if multiTab then
            local gx, _ = self:getGlobalPosition()
            local lx = ev.x - gx
            local spans = self:_tabSpans()
            if spans then
                for _, s in ipairs(spans) do
                    if lx >= s.x and lx < s.x + s.w then
                        if s.closeX and lx >= s.closeX and lx <= s.x + s.w - 2 then
                            s.win:close()
                            return
                        end
                        local targetWin = s.win
                        if s.index ~= node.active then
                            node:selectTab(s.index)
                        end
                        local tb = targetWin.titlebar
                        tb._tabDrag = {
                            node = node,
                            win = targetWin,
                            startX = ev.x,
                            startY = ev.y,
                        }
                        tb:captureMouse()
                        return
                    end
                end
            end
            -- Clicked to the right of the tabs in a floating tab group: drag the whole group.
            if node.floating then
                local wx, wy = win:getGlobalPosition()
                self._grabX, self._grabY = ev.x - wx, ev.y - wy
                self.dragging = true
                self:captureMouse()
            end
            return
        end

        if ev.presses == 2 and win:canMaximize() then
            win:toggleMaximize()
            return
        end
        if win.state == "maximized" then return end

        if win:isEdgeDocked() then
            self._undockDrag = { startX = ev.x, startY = ev.y }
            self:captureMouse()
            return
        end

        local gx, gy = win:getGlobalPosition()
        self._grabX, self._grabY = ev.x - gx, ev.y - gy
        self.dragging = true
        self:captureMouse()
    elseif t == "mousemove" and self._tabDrag then
        local td = self._tabDrag
        local tnode = td.node
        local twin = td.win
        if math.abs(ev.y - td.startY) > TEAROFF_THRESHOLD then
            self._tabDrag = nil
            self:_startTearOff(twin, ev)
        else
            local gx, _ = self:getGlobalPosition()
            local lx = ev.x - gx
            local spans = self:_tabSpans()
            if spans then
                for _, s in ipairs(spans) do
                    if lx >= s.x and lx < s.x + s.w then
                        local curIdx = tnode:indexOf(twin)
                        if curIdx and curIdx ~= s.index then
                            tnode:moveTab(curIdx, s.index)
                        end
                        break
                    end
                end
            end
        end
    elseif t == "mouseup" and ev.button == 1 and self._tabDrag then
        self._tabDrag = nil
        self:releaseMouse()
    elseif t == "mousemove" and self._undockDrag then
        local ud = self._undockDrag
        if math.abs(ev.x - ud.startX) > UNDOCK_THRESHOLD or math.abs(ev.y - ud.startY) > UNDOCK_THRESHOLD then
            self._undockDrag = nil
            self:_startTearOff(win, ev)
        end
    elseif t == "mouseup" and ev.button == 1 and self._undockDrag then
        self._undockDrag = nil
        self:releaseMouse()
    elseif t == "mousemove" and self.dragging then
        win:moveToGlobal(ev.x - self._grabX, ev.y - self._grabY)
        local m = win:getManager()
        if m and m.docking and win.dockable ~= false and not win:isModal() then
            m._draggingWindow = win
            m._dockZone = Dock.detectDropZone(m, win, ev.x, ev.y)
        end
    elseif t == "mouseup" and ev.button == 1 and self.dragging then
        self.dragging = false
        self:releaseMouse()
        local m = win:getManager()
        if m then
            local zone = m._dockZone
            m._draggingWindow = nil
            m._dockZone = nil
            if zone then
                m:dock(win, zone.side, zone.target)
            end
        end
    end
end

function Titlebar:drawSelf(r, x, y)
    Style.drawBackground(self, r, x, y)
    local pad = self:getStyle("padding", 6)
    local win = self.window
    if win and win:getFloatOffset() > 0 then -- banner: centered text, buttons outside it
        r:iconText(win.icon, win.title, x + pad, y, math.max(0, self.w - 2 * pad), self.h,
            "center", self:getStyle("fg"), Style.font(self, r), win.iconSize, self:getStyle("iconGap", 4))
        return
    end

    local spans = self:_tabSpans()
    if spans and win and win._dockNode then
        local node = win._dockNode
        local ctx = self:getContext()
        local theme = ctx and ctx.theme
        local accent = (theme and theme:color("accent")) or DEFAULT_ACCENT
        local fg = self:getStyle("fg") or DEFAULT_FG
        local fgMuted = theme and theme:color("textMuted")
        if not fgMuted then
            fallbackMuted[1], fallbackMuted[2], fallbackMuted[3] = fg[1] * 0.72, fg[2] * 0.72, fg[3] * 0.72
            fgMuted = fallbackMuted
        end
        local border = (theme and theme:color("border")) or DEFAULT_BORDER
        local font = Style.font(self, r)
        local right = self:_rightLimit()

        r:pushClip(x, y, math.max(0, right), self.h)
        for _, s in ipairs(spans) do
            local tx = x + s.x
            local tw = s.w
            local isAct = (s.index == node.active)
            local isHover = (self._hoverTab == s.index)
            if isAct then
                r:rect(tx, y + 1, tw, self.h - 1, TAB_ACTIVE_BG)
                r:rect(tx, y, tw, 2, accent)
            elseif isHover then
                r:rect(tx, y + 2, tw, self.h - 2, TAB_HOVER_BG)
            else
                r:rect(tx, y + 2, tw, self.h - 2, TAB_INACTIVE_BG)
            end
            r:rect(tx + tw - 1, y + 3, 1, math.max(0, self.h - 6), border)

            local textW = math.max(0, (s.closeX and (s.closeX - s.x - 8) or (tw - 12)))
            r:iconText(s.win.icon, s.win.title or "", tx + 6, y, textW, self.h,
                "left", isAct and fg or fgMuted, font, s.win.iconSize, self:getStyle("iconGap", 4))

            if s.closeX then
                local cx = x + s.closeX
                local cy = y + math.floor((self.h - 12) * 0.5)
                if self._hoverClose == s.index then
                    r:rect(cx, cy, 12, 12, CLOSE_HOVER_BG, 2)
                end
                r:printIn("×", cx, y, 12, self.h, "center", isAct and fg or fgMuted, font)
            end
        end
        r:popClip()
        return
    end

    local right = self:_rightLimit()
    r:iconText(win and win.icon, win and win.title or "", x + pad, y, math.max(0, right - 2 * pad),
        self.h, "left", self:getStyle("fg"), Style.font(self, r), win and win.iconSize, self:getStyle("iconGap", 4))
end

return Titlebar
