-- Canvas: free-form drawing area with pan/zoom, coordinate transformation, and event forwarding.
--
-- Perfect for viewports, map/tile/sprite editors, custom game HUDs, and interactive diagrams.
-- Props: onDraw, onUpdate, useCanvas, clearColor, checkerboard, checkerSize, checkerColor1,
-- checkerColor2, clip, zoomable, zoom, minZoom, maxZoom, zoomStep, pannable, panX, panY, panButton, dragPan.
-- Methods: toWorld, worldToLocal, globalToWorld, worldToGlobal, setZoom, zoomAt, setPan, centerOn, resetView, redraw.
-- Events: "canvasdown", "canvasup", "canvasmove", "canvaswheel", "canvaszoom", "canvaspan".
--
-- onDraw draws in world coordinates: (0, 0) is the widget's top-left corner in the default view and follows
-- pan and zoom. Renderer clips are not transformed: see docs/api/widgets-advanced.md.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")
local base = prefix:gsub("%.widgets$", "")
local Style = require(base .. ".render.style")

---Properties of `GUI.Canvas.new`.
---@class GUI.CanvasProps : GUI.ElementProps
---@field onDraw? fun(self: GUI.Canvas, r: GUI.Renderer, w: number, h: number)
---@field onUpdate? fun(self: GUI.Canvas, dt: number)
---@field useCanvas? boolean              # when true, caches drawing to an offscreen LÖVE Canvas (default false)
---@field clearColor? GUI.Color           # background clear color { r, g, b, a }
---@field checkerboard? boolean           # draws transparency checkerboard grid (default false)
---@field checkerSize? number             # size of checker squares in px (default 8)
---@field checkerColor1? GUI.Color        # primary checker square color
---@field checkerColor2? GUI.Color        # secondary checker square color
---@field clip? boolean                   # clips drawing to widget bounds (default true)
---@field zoomable? boolean               # enables mouse wheel zoom and +/- shortcuts (default false)
---@field zoom? number                    # initial zoom scale factor (default 1)
---@field minZoom? number                 # minimum allowed zoom level (default 0.1)
---@field maxZoom? number                 # maximum allowed zoom level (default 10.0)
---@field zoomStep? number                # zoom scale multiplier factor per wheel tick (default 1.15)
---@field pannable? boolean               # enables viewport panning (default false)
---@field panX? number                    # initial horizontal pan offset in px (default 0)
---@field panY? number                    # initial vertical pan offset in px (default 0)
---@field panButton? integer              # mouse button for dragging viewport (default 3 = middle click)
---@field dragPan? boolean                # enables click-and-drag panning (default true)
---@field onMouseDown? fun(self: GUI.Canvas, lx: number, ly: number, button: integer, istouch: boolean, wx: number, wy: number): boolean?
---@field onMouseUp? fun(self: GUI.Canvas, lx: number, ly: number, button: integer, istouch: boolean, wx: number, wy: number): boolean?
---@field onMouseMove? fun(self: GUI.Canvas, lx: number, ly: number, dx: number, dy: number, istouch: boolean, wx: number, wy: number): boolean?
---@field onWheel? fun(self: GUI.Canvas, dx: number, dy: number): boolean?
---@field onKeyDown? fun(self: GUI.Canvas, key: string, scancode: string, isrepeat: boolean): boolean?

---Canvas widget for custom drawing and interactive viewports.
---@class GUI.Canvas : GUI.Widget
---@field new fun(props?: GUI.CanvasProps): GUI.Canvas
---@field onDraw? fun(self: GUI.Canvas, r: GUI.Renderer, w: number, h: number)
---@field onUpdate? fun(self: GUI.Canvas, dt: number)
---@field useCanvas boolean
---@field clearColor GUI.Color|nil
---@field checkerboard boolean
---@field checkerSize number
---@field checkerColor1 GUI.Color
---@field checkerColor2 GUI.Color
---@field clip boolean
---@field zoomable boolean                # whether zoom by mouse wheel and keys is enabled
---@field zoom number                     # current zoom scale factor (default 1)
---@field minZoom number                  # minimum allowed zoom level
---@field maxZoom number                  # maximum allowed zoom level
---@field zoomStep number                 # zoom multiplier factor per wheel tick
---@field pannable boolean
---@field panX number
---@field panY number
---@field panButton integer
---@field dragPan boolean
local Canvas = Widget:extend()
Canvas.styleName = "canvas"
Canvas.defaultW, Canvas.defaultH = 300, 200

local DEFAULT_CHECK1 = { 0.82, 0.82, 0.86, 1 }
local DEFAULT_CHECK2 = { 0.92, 0.92, 0.95, 1 }

function Canvas:create(props)
    local el = Widget.create(self, props)
    el.focusable = not props or props.focusable ~= false -- Element.new already defaults it to false
    el.clip = el.clip == nil or el.clip
    el.zoomable = not not el.zoomable
    el.zoom = el.zoom or 1
    el.minZoom = el.minZoom or 0.1
    el.maxZoom = el.maxZoom or 10.0
    el.zoomStep = el.zoomStep or 1.15
    el.pannable = not not el.pannable
    el.panX = el.panX or 0
    el.panY = el.panY or 0
    el.panButton = el.panButton or 3 -- middle click by default
    el.dragPan = el.dragPan == nil or el.dragPan
    el.checkerboard = not not el.checkerboard
    el.checkerSize = el.checkerSize or 8
    el.checkerColor1 = el.checkerColor1 or DEFAULT_CHECK1
    el.checkerColor2 = el.checkerColor2 or DEFAULT_CHECK2
    el.useCanvas = not not el.useCanvas
    el._dirty = true
    el._isPanning = false
    el._panStartX, el._panStartY = 0, 0
    el._lastPanX, el._lastPanY = 0, 0
    return el
end

--- Marks the cached canvas (if useCanvas is true) for redrawing.
function Canvas:redraw()
    self._dirty = true
end

Canvas.invalidate = Canvas.redraw

--- Converts local coordinates (lx, ly) to canvas world coordinates (wx, wy).
---@param lx number
---@param ly number
---@return number wx
---@return number wy
function Canvas:toWorld(lx, ly)
    local z = self.zoom or 1
    if z == 0 then z = 1 end
    return (lx - self.panX) / z, (ly - self.panY) / z
end

--- Converts canvas world coordinates (wx, wy) to local coordinates (lx, ly).
---@param wx number
---@param wy number
---@return number lx
---@return number ly
function Canvas:worldToLocal(wx, wy)
    local z = self.zoom or 1
    return wx * z + self.panX, wy * z + self.panY
end

--- Converts global window coordinates (gx, gy) to canvas world coordinates (wx, wy).
---@param gx number
---@param gy number
---@return number wx
---@return number wy
function Canvas:globalToWorld(gx, gy)
    local lx, ly = self:toLocal(gx, gy)
    return self:toWorld(lx, ly)
end

--- Converts canvas world coordinates (wx, wy) to global window coordinates (gx, gy).
---@param wx number
---@param wy number
---@return number gx
---@return number gy
function Canvas:worldToGlobal(wx, wy)
    local lx, ly = self:worldToLocal(wx, wy)
    local gx, gy = self:getGlobalPosition()
    return gx + lx, gy + ly
end

--- Sets zoom level directly.
---@param zoom number
---@param anchorX? number # local X anchor (default center)
---@param anchorY? number # local Y anchor (default center)
function Canvas:setZoom(zoom, anchorX, anchorY)
    anchorX = anchorX or (self.w / 2)
    anchorY = anchorY or (self.h / 2)
    local newZoom = math.min(math.max(zoom, self.minZoom), self.maxZoom)
    if newZoom == self.zoom then return end

    local wx, wy = self:toWorld(anchorX, anchorY)
    self.zoom = newZoom
    self.panX = anchorX - wx * newZoom
    self.panY = anchorY - wy * newZoom
    self._dirty = true
    self:emit("canvaszoom", { zoom = self.zoom, panX = self.panX, panY = self.panY })
end

--- Zooms by a scale multiplier relative to an anchor point.
---@param factor number
---@param anchorX? number
---@param anchorY? number
function Canvas:zoomAt(factor, anchorX, anchorY)
    self:setZoom(self.zoom * factor, anchorX, anchorY)
end

--- Sets pan translation directly.
---@param panX number
---@param panY number
function Canvas:setPan(panX, panY)
    if self.panX == panX and self.panY == panY then return end
    self.panX = panX
    self.panY = panY
    self._dirty = true
    self:emit("canvaspan", { panX = panX, panY = panY })
end

--- Centers the viewport on a world coordinate (wx, wy).
---@param wx number
---@param wy number
function Canvas:centerOn(wx, wy)
    self:setPan(self.w / 2 - wx * self.zoom, self.h / 2 - wy * self.zoom)
end

--- Resets pan to (0, 0) and zoom to 1.
function Canvas:resetView()
    self.zoom = 1
    self.panX = 0
    self.panY = 0
    self._dirty = true
    self:emit("canvaszoom", { zoom = self.zoom, panX = self.panX, panY = self.panY })
end

function Canvas:updateSelf(dt)
    if self.onUpdate then
        self:onUpdate(dt)
    end
end

function Canvas:handleEvent(ev)
    local t = ev.type
    local lx, ly = ev.lx or 0, ev.ly or 0
    local wx, wy = self:toWorld(lx, ly)

    if t == "mousedown" then
        local isPanBtn = (ev.button == self.panButton) or (self.dragPan and ev.button == 1 and love and love.keyboard and love.keyboard.isDown("space"))
        if self.pannable and isPanBtn then
            self._isPanning = true
            self._panStartX, self._panStartY = ev.x, ev.y
            self._lastPanX, self._lastPanY = self.panX, self.panY
            self:captureMouse()
            ev:stopPropagation()
            return
        end

        if self.onMouseDown then
            if self:onMouseDown(lx, ly, ev.button, ev.istouch, wx, wy) then
                ev:stopPropagation()
                return
            end
        end
        self:emit("canvasdown", { lx = lx, ly = ly, wx = wx, wy = wy, button = ev.button, istouch = ev.istouch })

    elseif t == "mouseup" then
        if self._isPanning then
            self._isPanning = false
            self:releaseMouse()
            ev:stopPropagation()
            return
        end

        if self.onMouseUp then
            if self:onMouseUp(lx, ly, ev.button, ev.istouch, wx, wy) then
                ev:stopPropagation()
                return
            end
        end
        self:emit("canvasup", { lx = lx, ly = ly, wx = wx, wy = wy, button = ev.button, istouch = ev.istouch })

    elseif t == "mousemove" then
        if self._isPanning then
            local dx = ev.x - self._panStartX
            local dy = ev.y - self._panStartY
            self:setPan(self._lastPanX + dx, self._lastPanY + dy)
            ev:stopPropagation()
            return
        end

        if self.onMouseMove then
            if self:onMouseMove(lx, ly, ev.dx, ev.dy, ev.istouch, wx, wy) then
                ev:stopPropagation()
                return
            end
        end
        if self._listeners and self._listeners.canvasmove then
            self:emit("canvasmove", { lx = lx, ly = ly, wx = wx, wy = wy, dx = ev.dx, dy = ev.dy, istouch = ev.istouch })
        end

    elseif t == "wheel" then
        if self.zoomable then
            local factor = ev.dy > 0 and self.zoomStep or (1 / self.zoomStep)
            self:zoomAt(factor, lx, ly)
            self:emit("canvaswheel", { dx = ev.dx, dy = ev.dy, zoom = self.zoom, wx = wx, wy = wy })
            ev:stopPropagation()
            return
        elseif self.onWheel then
            if self:onWheel(ev.dx, ev.dy) then
                ev:stopPropagation()
                return
            end
        end
        self:emit("canvaswheel", { dx = ev.dx, dy = ev.dy, zoom = self.zoom, wx = wx, wy = wy })

    elseif t == "keydown" and ev.target == self then
        if self.onKeyDown and self:onKeyDown(ev.key, ev.scancode, ev.isrepeat) then
            ev:preventDefault()
            return
        end
        if self.zoomable then
            if ev.key == "=" or ev.key == "kp+" then
                self:zoomAt(self.zoomStep)
                ev:preventDefault()
            elseif ev.key == "-" or ev.key == "kp-" then
                self:zoomAt(1 / self.zoomStep)
                ev:preventDefault()
            elseif ev.key == "0" or ev.key == "home" then
                self:resetView()
                ev:preventDefault()
            end
        end
    end
end

-- Draws transparency checkerboard pattern inside (x, y, w, h).
local function drawCheckerboard(r, x, y, w, h, size, c1, c2)
    local cols = math.ceil(w / size)
    local rows = math.ceil(h / size)
    for ry = 0, rows - 1 do
        for rx = 0, cols - 1 do
            local color = ((rx + ry) % 2 == 0) and c1 or c2
            local bx = x + rx * size
            local by = y + ry * size
            local bw = math.min(size, x + w - bx)
            local bh = math.min(size, y + h - by)
            r:rect(bx, by, bw, bh, color)
        end
    end
end

function Canvas:drawContent(r, w, h)
    if self.onDraw then
        self:onDraw(r, w, h)
    end
end

-- Runs onDraw with pan and zoom on top of the current transform: (0, 0) is the world origin, which is
-- the widget's top-left corner (originX, originY) in the default view.
local function drawWorld(self, r, originX, originY)
    local gfx = r.gfx
    if not gfx.push then return self:drawContent(r, self.w, self.h) end -- graphics replacement without transforms
    gfx.push()
    gfx.translate(originX + self.panX, originY + self.panY)
    gfx.scale(self.zoom, self.zoom)
    self:drawContent(r, self.w, self.h)
    gfx.pop()
end

local function releaseCache(self)
    if self._canvas and self._canvas.release then self._canvas:release() end
    self._canvas = nil
end

-- Cached mode: redraws the offscreen canvas only when dirty and composites it at (x, y).
local function drawCached(self, r, x, y)
    local gfx = r.gfx
    local scale = r.scale or 1
    -- Canvases have whole pixels: comparing against a fractional size would recreate this one every frame.
    local pixelW, pixelH = math.ceil(self.w * scale), math.ceil(self.h * scale)
    if not self._canvas or self._canvasW ~= pixelW or self._canvasH ~= pixelH then
        releaseCache(self)
        self._canvas = gfx.newCanvas(pixelW, pixelH)
        self._canvasW, self._canvasH = pixelW, pixelH
        self._dirty = true
    end

    if self._dirty then
        self._dirty = false -- before drawing, so onDraw can request another redraw
        r:renderTo(self._canvas, function() drawWorld(self, r, 0, 0) end)
    end

    local alpha = r.alpha
    local mode, alphaMode = gfx.getBlendMode()
    gfx.setBlendMode("alpha", "premultiplied")
    gfx.setColor(alpha, alpha, alpha, alpha)
    -- Whole screen pixels keep the texels sharp; 1 / scale undoes the transform set by Renderer:begin.
    local drawX = math.floor(x * scale + 0.5) / scale
    local drawY = math.floor(y * scale + 0.5) / scale
    gfx.draw(self._canvas, drawX, drawY, 0, 1 / scale, 1 / scale)
    gfx.setBlendMode(mode, alphaMode)
end

function Canvas:drawSelf(r, x, y)
    local w, h = self.w, self.h
    if w <= 0 or h <= 0 then return end

    Style.drawBackground(self, r, x, y)

    local visible = not self.clip or r:pushClip(x, y, w, h)
    if visible then
        if self.checkerboard then
            drawCheckerboard(r, x, y, w, h, self.checkerSize, self.checkerColor1, self.checkerColor2)
        end
        if self.clearColor then
            r:rect(x, y, w, h, self.clearColor)
        end

        if self.useCanvas and r.gfx.newCanvas then
            drawCached(self, r, x, y)
        else
            r:resetState() -- onDraw must not inherit the color left by the background
            drawWorld(self, r, x, y)
        end
    end
    if self.clip then r:popClip() end -- also required when the clip is empty
end

function Canvas:onDestroy()
    releaseCache(self)
end

return Canvas

