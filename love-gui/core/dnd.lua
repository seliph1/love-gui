-- Drag & Drop: native drag and drop of payloads between elements, plus visual preview
-- and drop target highlighting. Also supports reordering within widgets (Tabs, List, Table).
local prefix = (...):match("^(.*)%.[^.]+$")
local Events = require(prefix .. ".events")
local base = prefix:gsub("%.core$", "")
local Style = require(base .. ".render.style")
local Icons = require(base .. ".render.icons")

---Options for starting a drag operation (`ctx.dnd:begin` / `el:beginDrag`).
---@class GUI.DragOptions
---@field data? any                                               # arbitrary payload carried by the drag
---@field type? string                                            # drag category/channel (default "default")
---@field dragType? string                                        # alias for `type`
---@field label? string                                           # text displayed in the default drag badge
---@field text? string                                            # alias for `label`
---@field icon? string                                            # icon name (from `GUI.Icons`) in the drag badge
---@field preview? GUI.Element|fun(r: GUI.Renderer, x: number, y: number, drag: GUI.DragState)
---@field offsetX? number                                         # preview X offset from cursor (default 12)
---@field offsetY? number                                         # preview Y offset from cursor (default 10)
---@field sourceIndex? integer                                    # optional item/row/tab index in the source widget

---Active drag state (`ctx.dnd.active`).
---@class GUI.DragState
---@field source GUI.Element
---@field data any
---@field type string
---@field label string
---@field icon string|nil
---@field preview GUI.Element|fun(r: GUI.Renderer, x: number, y: number, drag: GUI.DragState)|nil
---@field offsetX number
---@field offsetY number
---@field sourceIndex integer|nil
---@field startX number
---@field startY number
---@field x number
---@field y number
---@field target GUI.Element|nil
---@field validTarget boolean
---@field dropIndex integer|nil

---@class GUI.DragPending
---@field source GUI.Element
---@field startX number
---@field startY number
---@field opts GUI.DragOptions

---Drag & Drop manager (`ctx.dnd`).
---@class GUI.DragDrop
---@field ctx GUI.Context
---@field threshold number
---@field pending GUI.DragPending|nil
---@field active GUI.DragState|nil
---@field over GUI.Element|nil
local DragDrop = {}
DragDrop.__index = DragDrop

---@param ctx GUI.Context
---@return GUI.DragDrop
function DragDrop.new(ctx)
    ---@type GUI.DragDrop
    local self = setmetatable({
        ctx = ctx,
        threshold = 5,
        pending = nil,
        active = nil,
        over = nil,
    }, DragDrop)
    return self
end

---@return boolean
function DragDrop:isActive()
    return self.active ~= nil
end

---@return GUI.DragState|nil
function DragDrop:getActive()
    return self.active
end

-- Checks whether `el` accepts the active drag payload at global `(x, y)`.
---@param el GUI.Element
---@param drag GUI.DragState
---@param x number
---@param y number
---@return boolean
function DragDrop:canDropOn(el, drag, x, y)
    if not el or el._destroyed or not el:isEnabled() or not el:isShown() then return false end
    if el.canDrop then
        local ok = el:canDrop(drag, x, y)
        if ok ~= nil then return ok and true or false end
    end
    local dt = el.dropTarget
    if dt ~= nil then
        if dt == false then return false end
        if dt == true then return true end
        if type(dt) == "string" then return drag.type == dt end
        if type(dt) == "table" then
            for _, t in ipairs(dt) do
                if t == drag.type then return true end
            end
            return false
        end
        if type(dt) == "function" then
            return dt(drag.data, drag.type, drag.source, el, drag) and true or false
        end
    end
    -- Elements with a "drop" listener also accept drops matching their `dragType` (or any if unset).
    local ls = el._listeners and el._listeners.drop
    if ls and #ls > 0 then
        if el.dragType and el.dragType ~= drag.type then return false end
        return true
    end
    return false
end

-- Finds the topmost element at `(x, y)` (walking up the ancestor chain) that can accept `drag`.
---@param x number
---@param y number
---@param drag GUI.DragState
---@return GUI.Element|nil
function DragDrop:findDropTarget(x, y, drag)
    local el = self.ctx:hitTest(x, y)
    while el do
        if self:canDropOn(el, drag, x, y) then
            return el
        end
        el = el.parent
    end
    return nil
end

-- Records a potential drag on `mousedown` (button 1); starts once the mouse moves past `threshold`.
---@param hitEl GUI.Element|nil
---@param x number
---@param y number
function DragDrop:prepare(hitEl, x, y)
    self.pending = nil
    local el = hitEl
    while el do
        if not el._destroyed and el:isEnabled() then
            if type(el.getDragData) == "function" then
                local spec = el:getDragData(x, y)
                if spec ~= nil then
                    local opts = type(spec) == "table" and spec or { data = spec }
                    self.pending = { source = el, startX = x, startY = y, opts = opts }
                    return
                end
            elseif el.draggable then
                if type(el.draggable) == "function" then
                    local spec = el:draggable(x, y)
                    if spec then
                        local dragData = el.dragData
                        if dragData == nil then dragData = spec end
                        local opts = type(spec) == "table" and spec or {
                            data = dragData,
                            type = el.dragType,
                            label = el.dragLabel or el.text,
                            icon = el.dragIcon or el.icon,
                            preview = el.dragPreview,
                        }
                        self.pending = { source = el, startX = x, startY = y, opts = opts }
                        return
                    end
                else
                    local data = el.dragData
                    if type(data) == "function" then data = data(el, x, y) end
                    if data == nil then data = el end
                    self.pending = {
                        source = el, startX = x, startY = y,
                        opts = {
                            data = data,
                            type = el.dragType,
                            label = el.dragLabel or el.text,
                            icon = el.dragIcon or el.icon,
                            preview = el.dragPreview,
                        },
                    }
                    return
                end
            end
        end
        el = el.parent
    end
end

---Starts a drag session immediately from `source`. Returns true if the drag started (was not canceled).
---@param source GUI.Element
---@param opts? GUI.DragOptions
---@param x? number
---@param y? number
---@return boolean started
function DragDrop:begin(source, opts, x, y)
    if not source or source._destroyed or not source:isEnabled() then return false end
    if self.active then self:cancel() end
    self.pending = nil
    opts = opts or {}
    x = x or self.ctx.input.mx or 0
    y = y or self.ctx.input.my or 0

    local data = opts.data
    if data == nil then
        data = source.dragData
        if data == nil then data = source end
    end
    local dtype = opts.type or opts.dragType or source.dragType or "default"
    local label = opts.label or opts.text or source.dragLabel
    if label == nil then
        if type(data) == "string" or type(data) == "number" then
            label = tostring(data)
        elseif type(data) == "table" and (data.text or data.title or data.name) then
            label = tostring(data.text or data.title or data.name)
        elseif source.text then
            label = tostring(source.text)
        else
            label = tostring(dtype)
        end
    else
        label = tostring(label)
    end
    local icon = opts.icon or source.dragIcon or (type(data) == "table" and data.icon) or source.icon

    ---@type GUI.DragState
    local drag = {
        source = source,
        data = data,
        type = dtype,
        label = label,
        icon = icon,
        preview = opts.preview or source.dragPreview,
        offsetX = opts.offsetX or 12,
        offsetY = opts.offsetY or 10,
        sourceIndex = opts.sourceIndex,
        startX = x,
        startY = y,
        x = x,
        y = y,
        target = nil,
        validTarget = false,
        dropIndex = nil,
    }

    local ev = Events.emit("dragstart", source, {
        bubbles = false,
        x = x, y = y,
        source = source,
        data = drag.data,
        dragType = drag.type,
        payload = drag,
        index = drag.sourceIndex,
    })
    if ev.defaultPrevented then return false end

    -- Release any press capture held by the source widget (e.g. Button) so hover/drop targets work freely.
    if self.ctx.input.captured == source then
        if source.pressed ~= nil then source.pressed = false end
        self.ctx.input:release(source)
    end

    self.active = drag
    self:_updateTarget(x, y)
    return true
end

function DragDrop:_updateTarget(x, y)
    local drag = self.active
    if not drag then return end
    local newTarget = self:findDropTarget(x, y, drag)
    local oldTarget = drag.target

    if oldTarget ~= newTarget then
        if oldTarget and not oldTarget._destroyed then
            Events.emit("dragleave", oldTarget, {
                bubbles = false, always = true,
                x = x, y = y,
                source = drag.source, dropTarget = oldTarget,
                data = drag.data, dragType = drag.type, payload = drag,
            })
        end
        drag.target = newTarget
        self.over = newTarget
        drag.validTarget = false
        drag.dropIndex = nil
        if newTarget then
            Events.emit("dragenter", newTarget, {
                bubbles = false,
                x = x, y = y,
                source = drag.source, dropTarget = newTarget,
                data = drag.data, dragType = drag.type, payload = drag,
            })
        end
    end

    if newTarget and not newTarget._destroyed then
        local lx, ly = newTarget:toLocal(x, y)
        local dropIndex = nil
        if type(newTarget.getDropIndex) == "function" then
            dropIndex = newTarget:getDropIndex(lx, ly, drag)
        end
        drag.dropIndex = dropIndex
        local overEv = Events.emit("dragover", newTarget, {
            x = x, y = y,
            source = drag.source, dropTarget = newTarget,
            data = drag.data, dragType = drag.type, payload = drag,
            index = dropIndex, dropIndex = dropIndex, sourceIndex = drag.sourceIndex,
        })
        drag.validTarget = not overEv.defaultPrevented
        self.over = drag.validTarget and newTarget or nil
    else
        drag.validTarget = false
        drag.dropIndex = nil
        self.over = nil
    end
end

-- Called by `Input:mousemoved`. Returns true if a drag is active.
---@param x number
---@param y number
---@param dx number
---@param dy number
---@return boolean active
function DragDrop:mousemoved(x, y, dx, dy)
    local p = self.pending
    if p and not self.active then
        if not p.source or p.source._destroyed or not p.source:isShown() then
            self.pending = nil
        else
            local distSq = (x - p.startX) ^ 2 + (y - p.startY) ^ 2
            if distSq >= self.threshold * self.threshold then
                self:begin(p.source, p.opts, x, y)
            end
        end
    end
    local drag = self.active
    if not drag then return false end
    drag.x, drag.y = x, y
    self:_updateTarget(x, y)
    if not drag.source._destroyed then
        Events.emit("dragmove", drag.source, {
            bubbles = false,
            x = x, y = y, dx = dx, dy = dy,
            source = drag.source, dropTarget = drag.target,
            data = drag.data, dragType = drag.type, payload = drag,
            index = drag.dropIndex, dropIndex = drag.dropIndex, sourceIndex = drag.sourceIndex,
        })
    end
    return true
end

-- Completes the active drag on `mouseup` (button 1). Returns true if a drag was active.
---@param x number
---@param y number
---@return boolean handled
function DragDrop:finish(x, y)
    self.pending = nil
    local drag = self.active
    if not drag then return false end
    if x ~= drag.x or y ~= drag.y then
        drag.x, drag.y = x, y
        self:_updateTarget(x, y)
    end

    local target = drag.target
    local accepted = false
    if target and drag.validTarget and not target._destroyed then
        if type(target.onDrop) == "function" then
            accepted = target:onDrop(drag, x, y) ~= false
        else
            accepted = true
        end
        local dropEv = Events.emit("drop", target, {
            x = x, y = y,
            source = drag.source, dropTarget = target,
            data = drag.data, dragType = drag.type, payload = drag,
            index = drag.dropIndex, dropIndex = drag.dropIndex, sourceIndex = drag.sourceIndex,
        })
        if dropEv.defaultPrevented then accepted = false end
    end

    self.active = nil
    self.over = nil
    if drag.source and not drag.source._destroyed then
        Events.emit("dragend", drag.source, {
            bubbles = false,
            x = x, y = y,
            source = drag.source, dropTarget = target,
            data = drag.data, dragType = drag.type, payload = drag,
            index = drag.dropIndex, dropIndex = drag.dropIndex, sourceIndex = drag.sourceIndex,
            accepted = accepted, canceled = false,
        })
    end
    return true
end

---Cancels the active (or pending) drag session.
---@return boolean canceled
function DragDrop:cancel()
    self.pending = nil
    local drag = self.active
    if not drag then return false end
    local target = drag.target
    if target and not target._destroyed then
        Events.emit("dragleave", target, {
            bubbles = false, always = true,
            x = drag.x, y = drag.y,
            source = drag.source, dropTarget = target,
            data = drag.data, dragType = drag.type, payload = drag,
        })
    end
    self.active = nil
    self.over = nil
    if drag.source and not drag.source._destroyed then
        Events.emit("dragend", drag.source, {
            bubbles = false,
            x = drag.x, y = drag.y,
            source = drag.source, dropTarget = target,
            data = drag.data, dragType = drag.type, payload = drag,
            accepted = false, canceled = true,
        })
    end
    return true
end

function DragDrop:forget(el)
    if self.pending and self.pending.source == el then self.pending = nil end
    local drag = self.active
    if not drag then return end
    if drag.source == el then
        self:cancel()
    elseif drag.target == el then
        drag.target = nil
        self.over = nil
        drag.validTarget = false
        drag.dropIndex = nil
    end
end

function DragDrop:validate()
    if self.pending and (self.pending.source._destroyed or not self.pending.source:isShown()) then
        self.pending = nil
    end
    local drag = self.active
    if not drag then return end
    if drag.source._destroyed then
        self:cancel()
    elseif drag.target and (drag.target._destroyed or not drag.target:isShown()) then
        drag.target = nil
        self.over = nil
        drag.validTarget = false
        drag.dropIndex = nil
    end
end

---Draws drop target feedback and the floating drag preview on top of the UI.
---@param r GUI.Renderer
function DragDrop:draw(r)
    local drag = self.active
    if not drag then return end
    r:resetState()

    local theme = self.ctx.theme
    local accent = (theme and theme:color("accent")) or { 0.25, 0.46, 0.85, 1 }

    -- 1. Highlight the valid drop target (or its insertion line).
    local target = drag.target
    if target and drag.validTarget and not target._destroyed and target:isShown() then
        if type(target.drawDropIndicator) == "function" then
            target:drawDropIndicator(r, drag)
        else
            local gx, gy, gw, gh = target:getGlobalBounds()
            r:rect(gx, gy, gw, gh, { accent[1], accent[2], accent[3], 0.16 })
            r:border(gx, gy, gw, gh, { accent[1], accent[2], accent[3], 0.85 }, 2, 0)
        end
    end

    -- 2. Draw the drag ghost / preview near the cursor.
    local px, py = math.floor(drag.x + drag.offsetX), math.floor(drag.y + drag.offsetY)
    local preview = drag.preview
    if type(preview) == "function" then
        preview(r, px, py, drag)
        return
    elseif type(preview) == "table" and preview.draw then
        local prevAlpha = r.alpha
        r.alpha = prevAlpha * 0.85
        preview:draw(r, px - preview.x, py - preview.y)
        r.alpha = prevAlpha
        return
    end

    local src = drag.source
    local font = Style.font(src or self.ctx.root, r)
    local label = drag.label or ""
    local tw = font and font:getWidth(label) or (#label * 8)
    local th = font and font:getHeight() or 14
    local is = Icons.size(drag.icon)
    local gap = (is > 0 and #label > 0) and 4 or 0
    local padX, padY = 8, 4
    local bw = math.max(24, tw + is + gap + 2 * padX)
    local bh = math.max(is, th) + 2 * padY

    local bg = (theme and theme:color("surfaceAlt")) or { 0.15, 0.16, 0.19, 1 }
    local fg = (theme and theme:color("text")) or { 0.92, 0.93, 0.95, 1 }
    local border = drag.validTarget and accent or ((theme and theme:color("border")) or { 0.35, 0.37, 0.42, 1 })
    local radius = (theme and theme.metrics and theme.metrics.radius) or 3

    r:rect(px, py, bw, bh, { bg[1], bg[2], bg[3], 0.92 }, radius)
    r:border(px, py, bw, bh, border, 1, radius)
    r:iconText(drag.icon, label, px + padX, py, bw - 2 * padX, bh, "left", fg, font, nil, gap)
end

return DragDrop
