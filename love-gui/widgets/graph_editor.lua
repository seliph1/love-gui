-- GraphEditor: node graph editor (like Unity's Shader Graph / Blender nodes). An infinite
-- area with a grid, draggable nodes that have input (left) and output (right) ports,
-- Bézier-curve links, box selection, pan and zoom.
--
--   local ge = GUI.GraphEditor.new({ x = 10, y = 10, w = 640, h = 400 })
--   ge:addNode({ id = "a", title = "Color", x = 40, y = 60, outputs = { { name = "RGB", type = "color" } } })
--   ge:addNode({ id = "b", title = "Output", x = 300, y = 80, inputs = { { name = "Color", type = "color" } } })
--   ge:connect("a", 1, "b", 1)
--   ge:on("connect", function(ev) print(ev.link.fromNode, ev.link.toNode) end)
--
-- Node (`addNode`): id (unique; generated if missing), title, x, y (graph coordinates), w (160),
--   inputs/outputs (list of names or of `{ name, type, multi }`), color (header color),
--   bodyHeight (extra height between the ports and the bottom edge) and draw(r, node, x, y, w, h, zoom),
--   called to draw that body (in screen pixels). Extra fields (e.g. `data`) are kept.
-- Ports: `type` (default "any") defines the color and compatibility; an input accepts one link
--   (the new one replaces the old one) unless `multi = true`; an output accepts several.
-- Props: gridSize (24, in graph units), snap (0 = free; otherwise rounds the drag to that
--        step), minZoom (0.25), maxZoom (2), allowCycles (false), types (colors per port type),
--        compatible(fromType, toType) (default: equal or some "any"), readOnly (false).
-- API: addNode(def) -> node, removeNode(id), getNode(id), getNodes(), moveNode(id, x, y),
--      connect(fromId, fromPort, toId, toPort) -> link|nil, reason, disconnect(link), getLinks(),
--      canConnect(fromId, fromPort, toId, toPort) -> ok, reason, select(id [, additive]),
--      selectAll(), clearSelection(), getSelection(), deleteSelection(), clear(),
--      setView(panX, panY, zoom), zoomAt(lx, ly, zoom), fit([padding]),
--      screenToGraph(gx, gy), graphToScreen(x, y) (global screen coordinates).
-- Events (do not bubble): "connect"/"disconnect" (`ev.link`), "nodeadd"/"noderemove" (`ev.node`),
--   "nodemove" (`ev.node`, on release), "select" (`ev.selection`), "linkrelease" (link released on
--   empty space: `ev.node`, `ev.port`, `ev.output` (true if it came from an output), `ev.x`, `ev.y` in the graph).
-- Mouse: dragging from a port creates a link (grabbing the end of a connected input moves it);
--   dragging the background box-selects (Shift adds); middle/right button drags the view; the wheel
--   zooms at the cursor; clicking a link selects it. Keyboard (focused): Delete/Backspace removes the
--   selection, Ctrl+A selects all, Home frames the graph.
local prefix = (...):match("^(.*)%.[^.]+$")
local Widget = require(prefix .. ".widget")

---Definition of a port (or just the name).
---@class GUI.GraphPort
---@field name string
---@field type? string
---@field multi? boolean

---Definition of a node for `addNode` (`id` is generated if missing).
---@class GUI.GraphNodeDef
---@field id? string
---@field title? string
---@field x? number
---@field y? number
---@field w? number
---@field inputs? (string|GUI.GraphPort)[]
---@field outputs? (string|GUI.GraphPort)[]
---@field color? GUI.Color
---@field bodyHeight? number
---@field draw? fun(r: GUI.Renderer, node: GUI.GraphNode, x: number, y: number, w: number, h: number, zoom: number)
---@field data? any

---Node of the graph already added (normalized ports).
---@class GUI.GraphNode : GUI.GraphNodeDef
---@field id string
---@field title string
---@field x number
---@field y number
---@field w number
---@field inputs GUI.GraphPort[]
---@field outputs GUI.GraphPort[]
---@field selected boolean

---Output -> input link.
---@class GUI.GraphLink
---@field fromNode string
---@field fromPort integer
---@field toNode string
---@field toPort integer

---Properties of `GUI.GraphEditor.new`.
---@class GUI.GraphEditorProps : GUI.ElementProps
---@field gridSize? number
---@field snap? number
---@field minZoom? number
---@field maxZoom? number
---@field allowCycles? boolean
---@field readOnly? boolean
---@field types? table<string, GUI.Color>
---@field compatible? fun(fromType: string, toType: string): boolean

---Node graph editor with pan, zoom, links and selection.
---@class GUI.GraphEditor : GUI.Widget
---@field new fun(props?: GUI.GraphEditorProps): GUI.GraphEditor
---@field nodes GUI.GraphNode[]
---@field links GUI.GraphLink[]
---@field panX number
---@field panY number
---@field zoom number
local GraphEditor = Widget:extend()
GraphEditor.styleName = "graph"
GraphEditor.defaultW, GraphEditor.defaultH = 480, 320

local HEADER, ROW, PAD, PORT_R, DEFAULT_W = 24, 22, 8, 6, 160
local DRAG_THRESHOLD = 3

-- Port colors per type (override with the `types` prop).
local TYPE_COLORS = {
    any = { 0.62, 0.62, 0.66 },
    float = { 0.64, 0.64, 0.64 },
    int = { 0.36, 0.75, 0.55 },
    bool = { 0.80, 0.52, 0.65 },
    string = { 0.45, 0.62, 0.90 },
    vector = { 0.45, 0.45, 0.95 },
    color = { 0.90, 0.78, 0.25 },
    texture = { 0.95, 0.62, 0.30 },
}

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function isDown(...)
    return love and love.keyboard and love.keyboard.isDown(...) or false
end

local function normPorts(list)
    local out = {}
    for i, p in ipairs(list or {}) do
        if type(p) == "string" then p = { name = p } end
        out[i] = { name = p.name or "", type = p.type or "any", multi = p.multi or false }
    end
    return out
end

function GraphEditor:create(props)
    local el = Widget.create(self, props)
    el.focusable = true
    el.nodes, el.links = {}, {}
    el._byId = {}
    el._seq = 0
    el.panX, el.panY, el.zoom = el.panX or 0, el.panY or 0, el.zoom or 1
    el.gridSize = el.gridSize or 24
    el.snap = el.snap or 0
    el.minZoom = el.minZoom or 0.25
    el.maxZoom = el.maxZoom or 2
    if el.allowCycles == nil then el.allowCycles = false end
    el._pts = {}
    return el
end

---------------------------------------------------------------------------
-- Model: nodes and links
---------------------------------------------------------------------------

---@param def GUI.GraphNodeDef
---@return GUI.GraphNode
function GraphEditor:addNode(def)
    local n = {}
    for k, v in pairs(def) do n[k] = v end
    if n.id == nil then
        repeat self._seq = self._seq + 1; n.id = "node" .. self._seq until not self._byId[n.id]
    elseif self._byId[n.id] then
        error("GraphEditor: a node with id '" .. tostring(n.id) .. "' already exists", 2)
    end
    n.title = n.title or ""
    n.x, n.y, n.w = n.x or 0, n.y or 0, n.w or DEFAULT_W
    n.inputs, n.outputs = normPorts(def.inputs), normPorts(def.outputs)
    n.selected = n.selected or false
    self.nodes[#self.nodes + 1] = n
    self._byId[n.id] = n
    self:emit("nodeadd", { node = n })
    return n
end

---@param id string
---@return GUI.GraphNode|nil
function GraphEditor:getNode(id) return self._byId[id] end

---@return GUI.GraphNode[]
function GraphEditor:getNodes() return self.nodes end

---@return GUI.GraphLink[]
function GraphEditor:getLinks() return self.links end

---@param id string
---@param x number
---@param y number
function GraphEditor:moveNode(id, x, y)
    local n = self._byId[id]
    if n then n.x, n.y = x, y end
end

---@param id string
---@return boolean removed
function GraphEditor:removeNode(id)
    local n = self._byId[id]
    if not n then return false end
    for i = #self.links, 1, -1 do
        local l = self.links[i]
        if l.fromNode == id or l.toNode == id then self:disconnect(l) end
    end
    for i, o in ipairs(self.nodes) do
        if o == n then table.remove(self.nodes, i) break end
    end
    self._byId[id] = nil
    if self._hover and self._hover.node == n then self._hover = nil end
    self:emit("noderemove", { node = n })
    return true
end

function GraphEditor:clear()
    for i = #self.nodes, 1, -1 do self:removeNode(self.nodes[i].id) end
end

-- Is there a path from `from` to `target` following the links (output -> input)?
function GraphEditor:_reaches(from, target, seen)
    if from == target then return true end
    seen = seen or {}
    if seen[from] then return false end
    seen[from] = true
    for _, l in ipairs(self.links) do
        if l.fromNode == from and self:_reaches(l.toNode, target, seen) then return true end
    end
    return false
end

---@return boolean ok
---@return string|nil reason  # "node" | "port" | "same" | "type" | "cycle" | "exists"
function GraphEditor:canConnect(fromId, fromPort, toId, toPort)
    local a, b = self._byId[fromId], self._byId[toId]
    if not a or not b then return false, "node" end
    local out, inp = a.outputs[fromPort], b.inputs[toPort]
    if not out or not inp then return false, "port" end
    if a == b then return false, "same" end
    for _, l in ipairs(self.links) do
        if l.fromNode == fromId and l.fromPort == fromPort and l.toNode == toId and l.toPort == toPort then
            return false, "exists"
        end
    end
    local compat = self.compatible
    if compat then
        if not compat(out.type, inp.type) then return false, "type" end
    elseif out.type ~= inp.type and out.type ~= "any" and inp.type ~= "any" then
        return false, "type"
    end
    if not self.allowCycles and self:_reaches(toId, fromId) then return false, "cycle" end
    return true
end

---@return GUI.GraphLink|nil link
---@return string|nil reason
function GraphEditor:connect(fromId, fromPort, toId, toPort)
    local ok, reason = self:canConnect(fromId, fromPort, toId, toPort)
    if not ok then return nil, reason end
    local inp = self._byId[toId].inputs[toPort]
    if not inp.multi then
        for i = #self.links, 1, -1 do
            local l = self.links[i]
            if l.toNode == toId and l.toPort == toPort then self:disconnect(l) end
        end
    end
    local link = { fromNode = fromId, fromPort = fromPort, toNode = toId, toPort = toPort }
    self.links[#self.links + 1] = link
    self:emit("connect", { link = link })
    return link
end

---@param link GUI.GraphLink
---@return boolean removed
function GraphEditor:disconnect(link)
    for i, l in ipairs(self.links) do
        if l == link then
            table.remove(self.links, i)
            if self._selLink == link then self._selLink = nil end
            self:emit("disconnect", { link = link })
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Selection
---------------------------------------------------------------------------

---@return GUI.GraphNode[]
function GraphEditor:getSelection()
    local out = {}
    for _, n in ipairs(self.nodes) do if n.selected then out[#out + 1] = n end end
    return out
end

function GraphEditor:_notifySelect()
    self:emit("select", { selection = self:getSelection(), link = self._selLink })
end

---@param id string|nil
---@param additive? boolean  # Shift: toggles this node keeping the others
function GraphEditor:select(id, additive)
    local n = id and self._byId[id]
    if not additive then
        for _, o in ipairs(self.nodes) do o.selected = false end
        self._selLink = nil
    end
    if n then
        n.selected = additive and not n.selected or not additive
        if n.selected then -- brings to the front
            for i, o in ipairs(self.nodes) do
                if o == n then table.remove(self.nodes, i) break end
            end
            self.nodes[#self.nodes + 1] = n
        end
    end
    self:_notifySelect()
end

function GraphEditor:selectAll()
    for _, n in ipairs(self.nodes) do n.selected = true end
    self._selLink = nil
    self:_notifySelect()
end

function GraphEditor:clearSelection() self:select(nil) end

---@return integer removed
function GraphEditor:deleteSelection()
    if self.readOnly then return 0 end
    local count = 0
    if self._selLink then
        self:disconnect(self._selLink)
        count = count + 1
    end
    for _, n in ipairs(self:getSelection()) do
        self:removeNode(n.id)
        count = count + 1
    end
    if count > 0 then self:_notifySelect() end
    return count
end

---------------------------------------------------------------------------
-- View: pan, zoom and conversions
---------------------------------------------------------------------------

---@param panX number
---@param panY number
---@param zoom? number
function GraphEditor:setView(panX, panY, zoom)
    self.panX, self.panY = panX, panY
    if zoom then self.zoom = clamp(zoom, self.minZoom, self.maxZoom) end
end

--- Changes the zoom keeping the graph point under (lx, ly) fixed, in local coordinates.
---@param lx number
---@param ly number
---@param zoom number
function GraphEditor:zoomAt(lx, ly, zoom)
    zoom = clamp(zoom, self.minZoom, self.maxZoom)
    local gx, gy = (lx - self.panX) / self.zoom, (ly - self.panY) / self.zoom
    self.zoom = zoom
    self.panX, self.panY = lx - gx * zoom, ly - gy * zoom
end

--- Screen (global coordinates) -> graph.
---@param sx number
---@param sy number
---@return number x
---@return number y
function GraphEditor:screenToGraph(sx, sy)
    local gx, gy = self:getGlobalPosition()
    return (sx - gx - self.panX) / self.zoom, (sy - gy - self.panY) / self.zoom
end

--- Graph -> screen (global coordinates).
---@param x number
---@param y number
---@return number sx
---@return number sy
function GraphEditor:graphToScreen(x, y)
    local gx, gy = self:getGlobalPosition()
    return gx + self.panX + x * self.zoom, gy + self.panY + y * self.zoom
end

--- Height of the node in graph units.
---@param n GUI.GraphNode
---@return number
function GraphEditor:nodeHeight(n)
    local rows = math.max(#n.inputs, #n.outputs)
    return HEADER + rows * ROW + (n.bodyHeight or 0) + PAD
end

--- Frames all the nodes in the visible area.
---@param padding? number  # px (default 40)
function GraphEditor:fit(padding)
    if #self.nodes == 0 then return end
    padding = padding or 40
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(self.nodes) do
        x0, y0 = math.min(x0, n.x), math.min(y0, n.y)
        x1, y1 = math.max(x1, n.x + n.w), math.max(y1, n.y + self:nodeHeight(n))
    end
    local aw, ah = math.max(1, self.w - padding * 2), math.max(1, self.h - padding * 2)
    local z = clamp(math.min(aw / math.max(1, x1 - x0), ah / math.max(1, y1 - y0)), self.minZoom, self.maxZoom)
    self.zoom = z
    self.panX = (self.w - (x1 - x0) * z) / 2 - x0 * z
    self.panY = (self.h - (y1 - y0) * z) / 2 - y0 * z
end

---------------------------------------------------------------------------
-- Geometry in the widget's local pixels
---------------------------------------------------------------------------

-- Rectangle of the node on the local screen.
function GraphEditor:_rect(n)
    local z = self.zoom
    return self.panX + n.x * z, self.panY + n.y * z, n.w * z, self:nodeHeight(n) * z
end

-- Local position of a port's center (output = true: right side).
function GraphEditor:_portPos(n, index, output)
    local z = self.zoom
    local x = self.panX + (output and n.x + n.w or n.x) * z
    local y = self.panY + (n.y + HEADER + (index - 0.5) * ROW) * z
    return x, y
end

-- Port under (lx, ly): node, index, true if output. Walks from the front node to the back.
function GraphEditor:_portAt(lx, ly)
    local hit = math.max(PORT_R * self.zoom, 6) + 3
    for i = #self.nodes, 1, -1 do
        local n = self.nodes[i]
        local sx, sy, sw, sh = self:_rect(n)
        if lx >= sx - hit and lx <= sx + sw + hit and ly >= sy and ly <= sy + sh then
            for p = 1, #n.inputs do
                local px, py = self:_portPos(n, p, false)
                if (lx - px) ^ 2 + (ly - py) ^ 2 <= hit * hit then return n, p, false end
            end
            for p = 1, #n.outputs do
                local px, py = self:_portPos(n, p, true)
                if (lx - px) ^ 2 + (ly - py) ^ 2 <= hit * hit then return n, p, true end
            end
        end
    end
    return nil
end

local function nodeAt(self, lx, ly)
    for i = #self.nodes, 1, -1 do
        local n = self.nodes[i]
        local sx, sy, sw, sh = self:_rect(n)
        if lx >= sx and lx <= sx + sw and ly >= sy and ly <= sy + sh then return n end
    end
end

-- Horizontal Bézier curve from (x1,y1) to (x2,y2): fills `out` with {x,y,...} and returns it.
local function curve(out, x1, y1, x2, y2, z)
    local d = math.max(math.abs(x2 - x1) * 0.5, 50 * z)
    local c1, c2 = x1 + d, x2 - d
    local seg = clamp(math.floor((math.abs(x2 - x1) + math.abs(y2 - y1)) / 12), 8, 40)
    for i = 0, seg do
        local t = i / seg
        local m = 1 - t
        local a, b, c, e = m * m * m, 3 * m * m * t, 3 * m * t * t, t * t * t
        out[2 * i + 1] = a * x1 + b * c1 + c * c2 + e * x2
        out[2 * i + 2] = (a + b) * y1 + (c + e) * y2
    end
    for k = #out, 2 * seg + 3, -1 do out[k] = nil end
    return out
end

function GraphEditor:_linkCurve(l, out)
    local a, b = self._byId[l.fromNode], self._byId[l.toNode]
    local x1, y1 = self:_portPos(a, l.fromPort, true)
    local x2, y2 = self:_portPos(b, l.toPort, false)
    return curve(out, x1, y1, x2, y2, self.zoom)
end

local function distToSegment(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and clamp(((px - ax) * dx + (py - ay) * dy) / len2, 0, 1) or 0
    local cx, cy = ax + t * dx, ay + t * dy
    return math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2)
end

-- Link nearest to (lx, ly) within `tol` pixels (the top one wins ties).
function GraphEditor:_linkAt(lx, ly, tol)
    tol = tol or 6
    local pts = {}
    for i = #self.links, 1, -1 do
        local l = self.links[i]
        self:_linkCurve(l, pts)
        for k = 1, #pts - 3, 2 do
            if distToSegment(lx, ly, pts[k], pts[k + 1], pts[k + 2], pts[k + 3]) <= tol then return l end
        end
    end
end

---------------------------------------------------------------------------
-- Entrada
---------------------------------------------------------------------------

function GraphEditor:_snap(v)
    local s = self.snap
    return s > 0 and math.floor(v / s + 0.5) * s or v
end

function GraphEditor:_endDrag()
    local d = self._drag
    self._drag = nil
    if d then self:releaseMouse() end
    return d
end

function GraphEditor:_startDrag(d)
    self._drag = d
    self:captureMouse()
end

-- Tries to connect the dragged end to the port under (lx, ly); returns true if it created the link.
function GraphEditor:_dropLink(d, lx, ly)
    local n, p, isOut = self:_portAt(lx, ly)
    if n then
        if d.fromOutput and not isOut then
            return self:connect(d.node.id, d.port, n.id, p) ~= nil
        elseif not d.fromOutput and isOut then
            return self:connect(n.id, p, d.node.id, d.port) ~= nil
        end
    end
    return false
end

function GraphEditor:handleEvent(ev)
    local t = ev.type
    local gx, gy = self:getGlobalPosition()
    local lx, ly = (ev.x or 0) - gx, (ev.y or 0) - gy
    if t == "mousedown" then
        -- the `preventDefault` calls below cancel the automatic focus, so focus here (keyboard)
        local ctx = self:getContext()
        if ctx then ctx.focus:set(self) end
        if ev.button == 2 or ev.button == 3 then
            self:_startDrag({ kind = "pan", lx = lx, ly = ly })
            ev:preventDefault()
            return
        end
        if ev.button ~= 1 then return end
        if not self.readOnly then
            local n, p, isOut = self:_portAt(lx, ly)
            if n then
                local d = { kind = "link", node = n, port = p, fromOutput = isOut, lx = lx, ly = ly }
                if not isOut then
                    -- grab the end of an already connected input: drops the link and follows the origin
                    for _, l in ipairs(self.links) do
                        if l.toNode == n.id and l.toPort == p then
                            d.node, d.port, d.fromOutput = self._byId[l.fromNode], l.fromPort, true
                            self:disconnect(l)
                            break
                        end
                    end
                end
                self:_startDrag(d)
                ev:preventDefault()
                return
            end
        end
        local n = nodeAt(self, lx, ly)
        if n then
            local shift = isDown("lshift", "rshift")
            if not n.selected or shift then self:select(n.id, shift) end
            if n.selected and not self.readOnly then
                local starts = {}
                for _, s in ipairs(self:getSelection()) do starts[s] = { x = s.x, y = s.y } end
                self:_startDrag({ kind = "nodes", lx = lx, ly = ly, starts = starts, moved = false })
            end
            ev:preventDefault()
            return
        end
        local link = self:_linkAt(lx, ly)
        if link then
            self:select(nil)
            self._selLink = link
            self:_notifySelect()
            ev:preventDefault()
            return
        end
        local shift = isDown("lshift", "rshift")
        local base = {}
        if shift then for _, s in ipairs(self:getSelection()) do base[s] = true end end
        self:_startDrag({ kind = "box", lx = lx, ly = ly, x1 = lx, y1 = ly, base = base, shift = shift, moved = false })
        ev:preventDefault()
    elseif t == "mousemove" then
        local d = self._drag
        if not d then
            local n, p, isOut = self:_portAt(lx, ly)
            self._hover = n and { node = n, port = p, output = isOut } or nil
            return
        end
        if d.kind == "pan" then
            self.panX, self.panY = self.panX + (lx - d.lx), self.panY + (ly - d.ly)
            d.lx, d.ly = lx, ly
        elseif d.kind == "nodes" then
            local z = self.zoom
            local dx, dy = (lx - d.lx) / z, (ly - d.ly) / z
            if not d.moved and math.abs(lx - d.lx) < DRAG_THRESHOLD and math.abs(ly - d.ly) < DRAG_THRESHOLD then return end
            d.moved = true
            for n, s in pairs(d.starts) do n.x, n.y = self:_snap(s.x + dx), self:_snap(s.y + dy) end
        elseif d.kind == "link" then
            d.lx, d.ly = lx, ly
            local n, p, isOut = self:_portAt(lx, ly)
            self._hover = n and { node = n, port = p, output = isOut } or nil
        elseif d.kind == "box" then
            d.x1, d.y1 = lx, ly
            d.moved = d.moved or math.abs(lx - d.lx) >= DRAG_THRESHOLD or math.abs(ly - d.ly) >= DRAG_THRESHOLD
            if d.moved then
                local bx0, bx1 = math.min(d.lx, lx), math.max(d.lx, lx)
                local by0, by1 = math.min(d.ly, ly), math.max(d.ly, ly)
                for _, n in ipairs(self.nodes) do
                    local sx, sy, sw, sh = self:_rect(n)
                    local hit = sx < bx1 and sx + sw > bx0 and sy < by1 and sy + sh > by0
                    n.selected = hit or (d.base[n] == true)
                end
            end
        end
        ev:preventDefault()
    elseif t == "mouseup" then
        local d = self._drag
        if not d then return end
        self:_endDrag()
        if d.kind == "nodes" then
            if d.moved then
                for n in pairs(d.starts) do self:emit("nodemove", { node = n }) end
            end
        elseif d.kind == "link" then
            if not self:_dropLink(d, lx, ly) then
                local x, y = (lx - self.panX) / self.zoom, (ly - self.panY) / self.zoom
                self:emit("linkrelease", { node = d.node, port = d.port, output = d.fromOutput, x = x, y = y })
            end
            self._hover = nil
        elseif d.kind == "box" then
            if d.moved then self:_notifySelect()
            elseif not d.shift then self:select(nil) end
        end
    elseif t == "wheel" then
        self:zoomAt(lx, ly, self.zoom * 1.1 ^ (ev.dy or 0))
        ev:stopPropagation()
    elseif t == "pinch" then
        local scale = ev.scale or 1
        if scale ~= 1 then
            self:zoomAt(lx, ly, self.zoom * scale)
        end
        if ev.dx or ev.dy then
            self.panX = self.panX + (ev.dx or 0)
            self.panY = self.panY + (ev.dy or 0)
        end
        ev:stopPropagation()
    elseif t == "mouseleave" then
        if not self._drag then self._hover = nil end
    elseif t == "blur" then
        if self._drag then self:_endDrag() end
    elseif t == "keydown" and ev.target == self then
        local key = ev.key
        if key == "delete" or key == "backspace" then
            self:deleteSelection()
        elseif key == "a" and isDown("lctrl", "rctrl") then
            self:selectAll()
        elseif key == "home" then
            self:fit()
        else
            return
        end
        ev:preventDefault()
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

function GraphEditor:_typeColor(t)
    local custom = self.types and self.types[t]
    return custom or TYPE_COLORS[t] or self:getStyle("portColor", TYPE_COLORS.any)
end

function GraphEditor:_drawGrid(r, x, y)
    local step = self.gridSize * self.zoom
    if step < 6 then return end
    local minor, major = self:getStyle("gridColor"), self:getStyle("gridMajorColor")
    local w, h = self.w, self.h
    local ox, oy = self.panX % step, self.panY % step
    -- index (in the graph) of the first visible line, to mark the major ones (every 5)
    local i0 = -math.floor(self.panX / step)
    local j0 = -math.floor(self.panY / step)
    local k = 0
    while ox + k * step < w do
        local isMajor = (i0 + k) % 5 == 0
        if minor and (isMajor or step >= 10) then
            r:rect(x + math.floor(ox + k * step), y, 1, h, isMajor and major or minor)
        end
        k = k + 1
    end
    k = 0
    while oy + k * step < h do
        local isMajor = (j0 + k) % 5 == 0
        if minor and (isMajor or step >= 10) then
            r:rect(x, y + math.floor(oy + k * step), w, 1, isMajor and major or minor)
        end
        k = k + 1
    end
end

function GraphEditor:_drawLink(r, x, y, l, pts)
    local a, b = self._byId[l.fromNode], self._byId[l.toNode]
    local z = self.zoom
    local x1, y1 = self:_portPos(a, l.fromPort, true)
    local x2, y2 = self:_portPos(b, l.toPort, false)
    -- discards links entirely outside the visible area
    if (x1 < 0 and x2 < 0) or (x1 > self.w and x2 > self.w) or (y1 < 0 and y2 < 0) or (y1 > self.h and y2 > self.h) then return end
    curve(pts, x + x1, y + y1, x + x2, y + y2, z)
    local sel = l == self._selLink
    local color = sel and self:getStyle("selectedColor") or self:typeLinkColor(a.outputs[l.fromPort].type)
    r:line(pts, color, math.max(1.5, (sel and 3.5 or 2.5) * z))
end

function GraphEditor:typeLinkColor(t) return self:_typeColor(t) end

function GraphEditor:_drawNode(r, x, y, n, font, labels)
    local z = self.zoom
    local sx, sy, sw, sh = self:_rect(n)
    if not r:isVisible(x + sx - PORT_R * z, y + sy, sw + 2 * PORT_R * z, sh) then return end
    sx, sy = x + sx, y + sy
    local rad = self:getStyle("nodeRadius", 6) * z
    local hh = HEADER * z
    r:rect(sx, sy, sw, sh, self:getStyle("nodeBg"), rad)
    local head = n.color or self:getStyle("headerBg")
    r:rect(sx, sy, sw, hh, head, rad)
    if rad > 0 then r:rect(sx, sy + hh / 2, sw, hh / 2, head) end -- bottom corners of the header are square
    r:border(sx, sy, sw, sh, n.selected and self:getStyle("selectedColor") or self:getStyle("nodeBorder"),
        n.selected and 2 or 1, rad)
    if font then
        r:printIn(n.title, sx + PAD * z, sy, sw - 2 * PAD * z, hh, "left", self:getStyle("headerFg"), font)
    end
    if n.draw then
        local rows = math.max(#n.inputs, #n.outputs)
        local by = sy + (HEADER + rows * ROW) * z
        n.draw(r, n, sx, by, sw, (n.bodyHeight or 0) * z, z)
    end
    local pr = PORT_R * z
    local hov = self._hover
    local textColor = self:getStyle("fg")
    for side = 1, 2 do
        local isOut = side == 2
        local list = isOut and n.outputs or n.inputs
        for p, port in ipairs(list) do
            local px, py = self:_portPos(n, p, isOut)
            px, py = x + px, y + py
            local hot = hov and hov.node == n and hov.port == p and hov.output == isOut
            r:circle(px, py, hot and pr * 1.35 or pr, self:_typeColor(port.type))
            r:circle(px, py, hot and pr * 1.35 or pr, self:getStyle("nodeBorder"), 1)
            if labels and font and port.name ~= "" then
                local lw = sw / 2 - pr - 4 * z
                if isOut then
                    r:printIn(port.name, px - pr - 4 * z - lw, py - ROW * z / 2, lw, ROW * z, "right", textColor, font)
                else
                    r:printIn(port.name, px + pr + 4 * z, py - ROW * z / 2, lw, ROW * z, "left", textColor, font)
                end
            end
        end
    end
end

function GraphEditor:drawSelf(r, x, y)
    local w, h = self.w, self.h
    local bg = self:getStyle("bg")
    if bg then r:rect(x, y, w, h, bg) end
    r:pushClip(x, y, w, h)
    self:_drawGrid(r, x, y)

    local z = self.zoom
    local labels = z >= 0.45
    local font = labels and r:getFont(math.max(6, math.floor(self:getStyle("fontSize", 14) * z + 0.5))) or nil

    local pts = self._pts
    for _, l in ipairs(self.links) do self:_drawLink(r, x, y, l, pts) end
    for _, n in ipairs(self.nodes) do self:_drawNode(r, x, y, n, font, labels) end

    local d = self._drag
    if d and d.kind == "link" then
        local px, py = self:_portPos(d.node, d.port, d.fromOutput)
        local ax, ay, bx, by = px, py, d.lx, d.ly
        if not d.fromOutput then ax, ay, bx, by = d.lx, d.ly, px, py end
        curve(pts, x + ax, y + ay, x + bx, y + by, z)
        local port = (d.fromOutput and d.node.outputs or d.node.inputs)[d.port]
        r:line(pts, self:_typeColor(port.type), math.max(1.5, 2.5 * z))
    elseif d and d.kind == "box" and d.moved then
        local bx, by = math.min(d.lx, d.x1), math.min(d.ly, d.y1)
        local bw, bh = math.abs(d.x1 - d.lx), math.abs(d.y1 - d.ly)
        r:rect(x + bx, y + by, bw, bh, self:getStyle("boxFill"))
        r:border(x + bx, y + by, bw, bh, self:getStyle("selectedColor"), 1)
    end
    r:popClip()
    local bw = self:getStyle("borderWidth", 0)
    if bw and bw > 0 then r:border(x, y, w, h, self:getStyle("borderColor"), bw) end
end

return GraphEditor
