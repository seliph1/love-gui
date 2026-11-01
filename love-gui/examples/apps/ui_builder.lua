-- Visual UI Editor (WYSIWYG UI Builder) for love-gui.
-- Allows interactive construction, inspection, previewing and code export (Lua & JSON).
-- Run with: love . builder (or require("love-gui.examples.apps.ui_builder").build(gui))
local GUI = require("love-gui")
local JSON = require("love-gui.core.json")

local UIBuilder = {}

---------------------------------------------------------------------------
-- Preset Templates & Palette Definitions
---------------------------------------------------------------------------

local idCounter = 100
local function generateId(typeStr)
    local prefix = (typeStr or "widget"):lower()
    idCounter = idCounter + 1
    return string.format("%s_%d", prefix, idCounter)
end

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local copy = {}
    for k, v in pairs(t) do
        copy[k] = deepCopy(v)
    end
    return copy
end

function UIBuilder.createDefaultDoc()
    return {
        type = "Container",
        id = "root_panel",
        w = 420,
        h = 320,
        style = { bg = "@surface" },
        layout = { type = "flex", direction = "column", gap = 10, padding = 16 },
        children = {
            { type = "Label", id = "title_lbl", text = "Interactive UI Builder", layoutProps = { height = "auto" }, style = { fg = "@heading" } },
            { type = "Separator", id = "sep_1" },
            { type = "Label", id = "name_lbl", text = "Player Name:", layoutProps = { height = "auto" } },
            { type = "TextInput", id = "name_input", placeholder = "Enter name here...", layoutProps = { height = 28 } },
            {
                type = "HBox",
                id = "vol_row",
                gap = 8,
                align = "center",
                layoutProps = { height = 30 },
                children = {
                    { type = "Label", id = "vol_lbl", text = "Volume:", layoutProps = { width = 60, height = "auto" } },
                    { type = "Slider", id = "vol_slider", min = 0, max = 100, step = 1, value = 75, layoutProps = { grow = 1, height = "auto" } }
                }
            },
            { type = "Checkbox", id = "music_chk", text = "Enable background music", checked = true, layoutProps = { height = "auto" } },
            {
                type = "HBox",
                id = "btn_row",
                gap = 8,
                layoutProps = { height = 32 },
                children = {
                    { type = "Button", id = "btn_submit", text = "Save & Apply", layoutProps = { grow = 1 } },
                    { type = "Button", id = "btn_cancel", text = "Reset", w = 80 }
                }
            }
        }
    }
end

UIBuilder.DEFAULT_DOC = UIBuilder.createDefaultDoc()

UIBuilder.PALETTE = {
    { category = "Containers", items = {
        { label = "VBox (Column)", type = "VBox", spec = { type = "VBox", gap = 8, padding = 8, layoutProps = { grow = 1 }, children = {} } },
        { label = "HBox (Row)", type = "HBox", spec = { type = "HBox", gap = 8, padding = 8, layoutProps = { height = 36 }, children = {} } },
        { label = "Panel", type = "Panel", spec = { type = "Panel", gap = 8, padding = 12, layoutProps = { grow = 1 }, children = {} } },
        { label = "ScrollBox", type = "ScrollBox", spec = { type = "ScrollBox", layoutProps = { grow = 1 }, children = {} } },
    }},
    { category = "Basic Controls", items = {
        { label = "Button", type = "Button", spec = { type = "Button", text = "New Button", w = 110, h = 30 } },
        { label = "Checkbox", type = "Checkbox", spec = { type = "Checkbox", text = "Checkbox", checked = false, layoutProps = { height = "auto" } } },
        { label = "Radio", type = "Radio", spec = { type = "Radio", text = "Radio option", group = "group1", layoutProps = { height = "auto" } } },
        { label = "Toggle Switch", type = "Toggle", spec = { type = "Toggle", text = "Toggle feature", checked = true, layoutProps = { height = "auto" } } },
        { label = "Slider (Horizontal)", type = "Slider", spec = { type = "Slider", orientation = "horizontal", min = 0, max = 100, value = 50, layoutProps = { height = "auto" } } },
        { label = "Slider (Vertical)", type = "Slider", spec = { type = "Slider", orientation = "vertical", min = 0, max = 100, value = 50, w = 24, h = 100 } },
        { label = "SpinBox", type = "SpinBox", spec = { type = "SpinBox", min = 0, max = 100, step = 1, value = 10, layoutProps = { height = 26 } } },
        { label = "ProgressBar", type = "ProgressBar", spec = { type = "ProgressBar", min = 0, max = 100, value = 60, layoutProps = { height = 16 } } },
        { label = "Separator", type = "Separator", spec = { type = "Separator", layoutProps = { height = 2 } } },
    }},
    { category = "Text & Input", items = {
        { label = "Label", type = "Label", spec = { type = "Label", text = "Sample Text", layoutProps = { height = "auto" } } },
        { label = "TextInput", type = "TextInput", spec = { type = "TextInput", placeholder = "Type here...", layoutProps = { height = 28 } } },
        { label = "TextArea", type = "TextArea", spec = { type = "TextArea", text = "Line 1\nLine 2", rows = 3, layoutProps = { height = 65 } } },
        { label = "RichText", type = "RichText", spec = { type = "RichText", text = "Hello [color=#44bbff]World[/color]!", layoutProps = { height = "auto" } } },
    }},
    { category = "Data & Selection", items = {
        { label = "Dropdown", type = "Dropdown", spec = { type = "Dropdown", options = { "Option 1", "Option 2", "Option 3" }, selected = 1, layoutProps = { height = 28 } } },
        { label = "List", type = "List", spec = { type = "List", items = { "Item One", "Item Two", "Item Three" }, layoutProps = { height = 80 } } },
    }},
}

UIBuilder.PRESETS = {
    {
        name = "Default Form",
        spec = UIBuilder.createDefaultDoc()
    },
    {
        name = "Login Card",
        spec = {
            type = "Container", id = "login_card", w = 340, h = 280,
            style = { bg = "@surface" },
            layout = { type = "flex", direction = "column", gap = 10, padding = 16 },
            children = {
                { type = "Label", id = "login_title", text = "Account Login", layoutProps = { height = "auto" }, style = { fg = "@heading" } },
                { type = "Separator", id = "s_login" },
                { type = "Label", id = "lbl_email", text = "Email Address", layoutProps = { height = "auto" } },
                { type = "TextInput", id = "email_input", placeholder = "user@domain.com", layoutProps = { height = 28 } },
                { type = "Label", id = "lbl_pass", text = "Password", layoutProps = { height = "auto" } },
                { type = "TextInput", id = "pass_input", password = true, placeholder = "••••••••", layoutProps = { height = 28 } },
                { type = "Checkbox", id = "chk_remember", text = "Remember credentials", checked = true, layoutProps = { height = "auto" } },
                {
                    type = "HBox", id = "login_btns", gap = 8, layoutProps = { height = 32 },
                    children = {
                        { type = "Button", id = "btn_login", text = "Sign In", layoutProps = { grow = 1 } },
                        { type = "Button", id = "btn_cancel", text = "Cancel", w = 80 }
                    }
                }
            }
        }
    },
    {
        name = "Audio Mixer",
        spec = {
            type = "Container", id = "audio_mixer", w = 400, h = 260,
            style = { bg = "@surface" },
            layout = { type = "flex", direction = "column", gap = 12, padding = 14 },
            children = {
                { type = "Label", id = "mix_title", text = "Sound Equalizer", layoutProps = { height = "auto" }, style = { fg = "@heading" } },
                { type = "Separator", id = "s_mix" },
                {
                    type = "HBox", id = "channels", gap = 16, justify = "center", layoutProps = { grow = 1 },
                    children = {
                        {
                            type = "VBox", id = "ch_bass", gap = 6, align = "center",
                            children = {
                                { type = "Slider", id = "sl_bass", orientation = "vertical", min = 0, max = 100, value = 75, w = 24, h = 110 },
                                { type = "Label", id = "lbl_bass", text = "Bass", layoutProps = { height = "auto" } }
                            }
                        },
                        {
                            type = "VBox", id = "ch_mid", gap = 6, align = "center",
                            children = {
                                { type = "Slider", id = "sl_mid", orientation = "vertical", min = 0, max = 100, value = 50, w = 24, h = 110 },
                                { type = "Label", id = "lbl_mid", text = "Mid", layoutProps = { height = "auto" } }
                            }
                        },
                        {
                            type = "VBox", id = "ch_treble", gap = 6, align = "center",
                            children = {
                                { type = "Slider", id = "sl_treble", orientation = "vertical", min = 0, max = 100, value = 85, w = 24, h = 110 },
                                { type = "Label", id = "lbl_treble", text = "Treble", layoutProps = { height = "auto" } }
                            }
                        },
                        {
                            type = "VBox", id = "ch_master", gap = 6, align = "center",
                            children = {
                                { type = "Slider", id = "sl_master", orientation = "vertical", min = 0, max = 100, value = 60, w = 24, h = 110 },
                                { type = "Label", id = "lbl_master", text = "Master", layoutProps = { height = "auto" } }
                            }
                        }
                    }
                },
                { type = "Toggle", id = "toggle_mute", text = "Mute Master Audio", checked = false, layoutProps = { height = "auto" } }
            }
        }
    }
}

---------------------------------------------------------------------------
-- Pure Model Manipulation Functions
---------------------------------------------------------------------------

---Finds a node by id in the specification tree.
---@param node table
---@param id? string
---@param parent? table
---@param index? integer
---@return table|nil node, table|nil parent, integer|nil index
function UIBuilder.findNode(node, id, parent, index)
    if not node or not id then return nil end
    if node.id == id then return node, parent, index end
    if node.children then
        for i, ch in ipairs(node.children) do
            local found, p, idx = UIBuilder.findNode(ch, id, node, i)
            if found then return found, p, idx end
        end
    end
    return nil
end

---Adds a child specification node into target parent container.
---@param root table
---@param parentId? string
---@param nodeSpec table
---@param index? integer
---@return boolean success, string newId
function UIBuilder.addNode(root, parentId, nodeSpec, index)
    local target, parent
    if parentId then
        target, parent = UIBuilder.findNode(root, parentId)
    end
    local dest = nil
    if target then
        local isCont = target.type == "Container" or target.type == "VBox" or target.type == "HBox" or target.type == "Panel" or target.type == "ScrollBox"
        if isCont or target.children then
            dest = target
        else
            dest = parent or root
        end
    else
        dest = root
    end

    dest.children = dest.children or {}
    local clone = deepCopy(nodeSpec)
    if not clone.id or clone.id == "" then
        clone.id = generateId(clone.type)
    end

    if index and index <= #dest.children + 1 then
        table.insert(dest.children, index, clone)
    else
        table.insert(dest.children, clone)
    end
    return true, clone.id
end

---Removes a node by id. The root node cannot be removed.
---@param root table
---@param id string
---@return boolean removed
function UIBuilder.removeNode(root, id)
    if not root or not id or root.id == id then return false end
    local node, parent, idx = UIBuilder.findNode(root, id)
    if not node or not parent or not idx then return false end
    table.remove(parent.children, idx)
    return true
end

local function cloneWithNewIds(node)
    local clone = deepCopy(node)
    local function assignNewIds(n)
        n.id = generateId(n.type)
        if n.children then
            for _, ch in ipairs(n.children) do assignNewIds(ch) end
        end
    end
    assignNewIds(clone)
    return clone
end

---Duplicates a node and places the clone next to it.
---@param root table
---@param id string
---@return table|nil clone
function UIBuilder.duplicateNode(root, id)
    local node, parent, idx = UIBuilder.findNode(root, id)
    if not node or not parent or not idx then return nil end
    local clone = cloneWithNewIds(node)
    table.insert(parent.children, idx + 1, clone)
    return clone
end

---Moves a node up (-1) or down (1) among its siblings.
---@param root table
---@param id string
---@param delta integer
---@return boolean moved
function UIBuilder.moveNode(root, id, delta)
    local node, parent, idx = UIBuilder.findNode(root, id)
    if not node or not parent or not parent.children or not idx then return false end
    local newIdx = idx + delta
    if newIdx < 1 or newIdx > #parent.children then return false end
    table.remove(parent.children, idx)
    table.insert(parent.children, newIdx, node)
    return true
end

---Serializes a specification table to formatted Lua code.
---@param val any
---@param indent? integer
---@return string
function UIBuilder.toLua(val, indent)
    indent = indent or 0
    local pad = string.rep("  ", indent)
    local nextPad = string.rep("  ", indent + 1)
    if type(val) == "string" then
        return string.format("%q", val)
    elseif type(val) == "number" or type(val) == "boolean" then
        return tostring(val)
    elseif type(val) == "table" then
        local isArray = #val > 0
        if isArray then
            local parts = {}
            for _, v in ipairs(val) do
                parts[#parts + 1] = nextPad .. UIBuilder.toLua(v, indent + 1)
            end
            return "{\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "}"
        else
            local parts = {}
            local keys = {}
            for k in pairs(val) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b)
                local order = { type = 1, id = 2, text = 3, w = 4, h = 5, layout = 6, layoutProps = 7, children = 99 }
                local oa, ob = order[a] or 50, order[b] or 50
                if oa ~= ob then return oa < ob end
                return tostring(a) < tostring(b)
            end)
            for _, k in ipairs(keys) do
                local v = val[k]
                local kStr = tostring(k):match("^[%a_][%w_]*$") and tostring(k) or string.format("[%q]", tostring(k))
                parts[#parts + 1] = nextPad .. kStr .. " = " .. UIBuilder.toLua(v, indent + 1)
            end
            return "{\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "}"
        end
    end
    return "nil"
end

---Serializes a specification to formatted JSON.
---@param doc table
---@return string
function UIBuilder.toJSON(doc)
    return JSON.encode(doc, true)
end

---Deserializes JSON string into a specification tree.
---@param jsonStr string
---@return table|nil doc, string|nil err
function UIBuilder.fromJSON(jsonStr)
    local ok, res = pcall(JSON.decode, jsonStr)
    if not ok then return nil, tostring(res) end
    if type(res) ~= "table" or not res.type then return nil, "Invalid UI specification" end
    return res
end

---------------------------------------------------------------------------
-- Selection Overlay (Canvas Highlight & Click Picker)
---------------------------------------------------------------------------

local function hitTestNode(el, gx, gy)
    if not el or not el.visible then return nil end
    local ex, ey = el:getGlobalPosition()
    if gx >= ex and gx <= ex + el.w and gy >= ey and gy <= ey + el.h then
        for i = #el.children, 1, -1 do
            local found = hitTestNode(el.children[i], gx, gy)
            if found then return found end
        end
        return el
    end
    return nil
end

---------------------------------------------------------------------------
-- Application Builder
---------------------------------------------------------------------------

---Builds the UI Builder application.
---@param gui GUI.Context
---@param opts? table
---@return GUI.Container|GUI.Window app
function UIBuilder.build(gui, opts)
    opts = opts or {}
    local THEMES = GUI.Theme.list()
    local curTheme = 1
    for i, t in ipairs(THEMES) do if t == gui.theme.name then curTheme = i end end

    local doc = deepCopy(UIBuilder.DEFAULT_DOC)
    local selectedId = doc.id
    local mode = "edit" -- "edit" or "preview"
    local refs = {}
    local previewRoot = nil
    local history = { undo = {}, redo = {} }

    local function pushUndo()
        history.undo[#history.undo + 1] = deepCopy(doc)
        history.redo = {}
        if #history.undo > 40 then table.remove(history.undo, 1) end
    end

    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "column", gap = 0 })
    gui:add(app)

    local statusLabel = nil
    local function say(msg)
        if statusLabel then statusLabel:setText(msg, false) end
    end

    -- Forward declarations
    local rebuildPreview, rebuildTree, rebuildInspector, selectNode

    -- -------------------------------------------------------------------------
    -- Top Toolbar
    -- -------------------------------------------------------------------------
    local toolbar = GUI.Container.new({ layoutProps = { height = 40 } })
    toolbar:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 6, right = 12, bottom = 6 }, align = "center" })

    toolbar:add(GUI.Label.new({ text = "UI Builder", layoutProps = { width = "auto", height = "auto" }, style = { fg = "@heading" } }))
    toolbar:add(GUI.Separator.new({ vertical = true, layoutProps = { width = 2, height = 24 } }))

    -- Mode Switcher
    local editBtn = toolbar:add(GUI.Button.new({ text = "✏️ Edit Mode", layoutProps = { width = 95, height = 26 } }))
    local prevBtn = toolbar:add(GUI.Button.new({ text = "▶ Interactive", layoutProps = { width = 105, height = 26 } }))

    local function updateModeButtons()
        if mode == "edit" then
            editBtn.style = { bg = "@accent", fg = { 1, 1, 1, 1 } }
            prevBtn.style = nil
        else
            editBtn.style = nil
            prevBtn.style = { bg = "@accent", fg = { 1, 1, 1, 1 } }
        end
    end
    updateModeButtons()

    editBtn:on("action", function()
        mode = "edit"
        updateModeButtons()
        rebuildPreview()
        say("Edit mode enabled - click widgets to inspect and configure.")
    end)
    prevBtn:on("action", function()
        mode = "preview"
        updateModeButtons()
        rebuildPreview()
        say("Interactive preview active - test clicks, sliders and typing live!")
    end)

    toolbar:add(GUI.Separator.new({ vertical = true, layoutProps = { width = 2, height = 24 } }))

    -- Undo / Redo buttons
    local undoBtn = toolbar:add(GUI.Button.new({ text = "↶ Undo", layoutProps = { width = 65, height = 26 } }))
    local redoBtn = toolbar:add(GUI.Button.new({ text = "↷ Redo", layoutProps = { width = 65, height = 26 } }))

    local function doUndo()
        if #history.undo > 0 then
            history.redo[#history.redo + 1] = deepCopy(doc)
            doc = table.remove(history.undo)
            if not UIBuilder.findNode(doc, selectedId) then selectedId = doc.id end
            rebuildPreview()
            rebuildTree()
            rebuildInspector()
            say("Undo action")
        end
    end

    local function doRedo()
        if #history.redo > 0 then
            history.undo[#history.undo + 1] = deepCopy(doc)
            doc = table.remove(history.redo)
            if not UIBuilder.findNode(doc, selectedId) then selectedId = doc.id end
            rebuildPreview()
            rebuildTree()
            rebuildInspector()
            say("Redo action")
        end
    end

    undoBtn:on("action", doUndo)
    redoBtn:on("action", doRedo)

    toolbar:add(GUI.Separator.new({ vertical = true, layoutProps = { width = 2, height = 24 } }))

    -- Presets dropdown
    toolbar:add(GUI.Label.new({ text = "Template:", layoutProps = { width = "auto", height = "auto" }, style = { fg = "@textDisabled" } }))
    local presetNames = {}
    for _, p in ipairs(UIBuilder.PRESETS) do presetNames[#presetNames + 1] = p.name end
    local presetDD = toolbar:add(GUI.Dropdown.new({ options = presetNames, selected = 1, layoutProps = { width = 120, height = 26 } }))
    presetDD:on("change", function(ev)
        for _, p in ipairs(UIBuilder.PRESETS) do
            if p.name == ev.item then
                pushUndo()
                doc = deepCopy(p.spec)
                selectedId = doc.id
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                say("Loaded template: " .. p.name)
                break
            end
        end
    end)

    -- Spacer
    toolbar:add(GUI.Element.new({ transparent = true, layoutProps = { grow = 1 } }))

    -- Code Export Modal Button
    local codeBtn = toolbar:add(GUI.Button.new({ text = "⚡ Code / Export", layoutProps = { width = 115, height = 26 } }))

    -- Theme Switcher
    toolbar:add(GUI.Label.new({ text = "Theme:", layoutProps = { width = "auto", height = "auto" }, style = { fg = "@textDisabled" } }))
    local themeDD = toolbar:add(GUI.Dropdown.new({ options = THEMES, selected = curTheme, layoutProps = { width = 110, height = 26 } }))
    themeDD:on("change", function(ev)
        gui:setTheme(ev.item)
        say("Applied theme: " .. ev.item)
    end)

    app:add(toolbar)

    -- -------------------------------------------------------------------------
    -- Main Body: Palette (Left) | Canvas (Center) | Inspector (Right)
    -- -------------------------------------------------------------------------
    local body = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    body:setLayout("flex", { direction = "row", gap = 0 })
    app:add(body)

    -- LEFT: PALETTE
    local palettePanel = GUI.Container.new({ layoutProps = { width = 190 } })
    palettePanel:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
    palettePanel:add(GUI.Label.new({ text = "WIDGET PALETTE", layoutProps = { height = "auto" }, style = { fg = "@heading" } }))
    palettePanel:add(GUI.Separator.new())

    local paletteScroll = palettePanel:add(GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 } }))
    paletteScroll:setLayout("flex", { direction = "column", gap = 12 })

    for _, cat in ipairs(UIBuilder.PALETTE) do
        local catCol = paletteScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = "auto" } }))
        catCol:setLayout("flex", { direction = "column", gap = 4 })
        catCol:add(GUI.Label.new({ text = cat.category, layoutProps = { height = "auto" }, style = { fg = "@accent" } }))
        for _, item in ipairs(cat.items) do
            local btn = catCol:add(GUI.Button.new({ text = "+ " .. item.label, align = "left", layoutProps = { height = 24 } }))
            btn:on("action", function()
                pushUndo()
                local _, newId = UIBuilder.addNode(doc, selectedId, item.spec)
                selectedId = newId
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                say("Added " .. item.label)
            end)
        end
    end
    body:add(palettePanel)

    -- CENTER: CANVAS / WORKSPACE
    local canvasArea = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    canvasArea:setLayout("flex", { direction = "column", gap = 0 })

    -- Canvas Workspace (scrollable center with neutral backdrop)
    local canvasWorkspace = GUI.Container.new({
        transparent = false,
        overflow = "auto",
        style = { bg = { 0.12, 0.12, 0.14, 1 } },
        layoutProps = { grow = 1 }
    })
    canvasWorkspace:setLayout("flex", { direction = "column", align = "center", justify = "center", padding = 30 })

    -- Container holding the live preview
    local previewHolder = GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } })
    previewHolder:setLayout("flex", { direction = "column", gap = 0 })
    canvasWorkspace:add(previewHolder)

    -- Overlay that draws selection bounding box and intercepts clicks in Edit Mode
    local SelectionOverlay = GUI.Element:extend()
    function SelectionOverlay:create(props)
        local el = GUI.Element.create(self, props)
        el.hittable = true
        el.layoutIgnore = true
        return el
    end

    function SelectionOverlay:drawSelf(r, x, y)
        if mode ~= "edit" or not selectedId or not refs or not refs[selectedId] then return end
        local target = refs[selectedId]
        if target:isDestroyed() then return end
        local gx, gy = target:getGlobalPosition()
        local gw, gh = target.w, target.h

        -- Highlight outline
        r:rect(gx - 2, gy - 2, gw + 4, 2, { 0.2, 0.6, 1, 0.9 })
        r:rect(gx - 2, gy + gh, gw + 4, 2, { 0.2, 0.6, 1, 0.9 })
        r:rect(gx - 2, gy, 2, gh, { 0.2, 0.6, 1, 0.9 })
        r:rect(gx + gw, gy, 2, gh, { 0.2, 0.6, 1, 0.9 })

        -- 4 corner handle markers
        local s = 6
        local hs = s / 2
        local corners = {
            { gx - hs, gy - hs },
            { gx + gw - hs, gy - hs },
            { gx - hs, gy + gh - hs },
            { gx + gw - hs, gy + gh - hs },
        }
        for _, c in ipairs(corners) do
            r:rect(c[1], c[2], s, s, { 1, 1, 1, 1 })
            r:border(c[1], c[2], s, s, { 0.2, 0.6, 1, 1 }, 1)
        end

        -- Floating dimension pill tag above element
        local node = UIBuilder.findNode(doc, selectedId)
        local tag = string.format("%s#%s (%d×%d)", node and node.type or "Element", selectedId, gw, gh)
        local font = r:getFont(11)
        local tw = font:getWidth(tag) + 12
        local th = 20
        local ty = gy - th - 4
        if ty < y then ty = gy + 4 end
        r:rect(gx, ty, tw, th, { 0.1, 0.35, 0.75, 0.95 }, 3)
        r:printIn(tag, gx + 6, ty + 2, tw - 12, th - 4, "center", { 1, 1, 1, 1 }, font)
    end

    function SelectionOverlay:handleEvent(ev)
        if mode ~= "edit" then return end
        if ev.type == "mousedown" and ev.button == 1 then
            local hit = hitTestNode(previewRoot, ev.x, ev.y)
            local curr = hit
            while curr and not curr.id and curr ~= previewRoot do
                curr = curr.parent
            end
            if curr and curr.id then
                selectNode(curr.id)
            else
                selectNode(doc.id)
            end
            ev:stopPropagation()
        end
    end

    local selOverlay = SelectionOverlay:create({ layoutIgnore = true, hittable = (mode == "edit") })
    canvasWorkspace:add(selOverlay)
    function canvasWorkspace:layoutSelf()
        if selOverlay then
            selOverlay:_setBounds(0, 0, self.w, self.h)
        end
    end

    canvasArea:add(canvasWorkspace)
    body:add(canvasArea)

    -- RIGHT: INSPECTOR & HIERARCHY TABS
    local rightPanel = GUI.Container.new({ layoutProps = { width = 290 } })
    rightPanel:setLayout("flex", { direction = "column", gap = 0 })

    local rightTabs = rightPanel:add(GUI.Tabs.new({
        tabs = {
            { title = "Properties" },
            { title = "Hierarchy" },
        },
        layoutProps = { grow = 1 }
    }))

    -- Tab 1: Properties
    local propTab = assert(rightTabs:getContent(1))
    propTab:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
    local propScroll = propTab:add(GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 } }))
    propScroll:setLayout("flex", { direction = "column", gap = 8 })

    -- Tab 2: Hierarchy (Tree View)
    local hierTab = assert(rightTabs:getContent(2))
    hierTab:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
    hierTab:add(GUI.Label.new({ text = "COMPONENT TREE", layoutProps = { height = "auto" }, style = { fg = "@heading" } }))
    hierTab:add(GUI.Separator.new())
    local treeView = hierTab:add(GUI.Tree.new({ layoutProps = { grow = 1 }, nodes = {} }))
    treeView:on("change", function()
        local n = treeView:getSelectedNode()
        if n and n.nodeId and n.nodeId ~= selectedId then
            selectNode(n.nodeId)
        end
    end)
    body:add(rightPanel)

    -- -------------------------------------------------------------------------
    -- Bottom Status Bar
    -- -------------------------------------------------------------------------
    local statusBar = GUI.Container.new({ layoutProps = { height = 26 } })
    statusBar:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 4, right = 12, bottom = 4 }, align = "center" })
    statusLabel = statusBar:add(GUI.Label.new({ text = "Ready · Edit Mode", layoutProps = { grow = 1, height = "auto" } }))
    local countLabel = statusBar:add(GUI.Label.new({ text = "0 elements", layoutProps = { width = 120, height = "auto" }, style = { fg = "@textDisabled" } }))
    app:add(statusBar)

    -- -------------------------------------------------------------------------
    -- View & Model Synchronization
    -- -------------------------------------------------------------------------

    local function countElements(node)
        local count = 1
        if node.children then
            for _, ch in ipairs(node.children) do count = count + countElements(ch) end
        end
        return count
    end

    local function buildTreeNodes(node)
        local title = string.format("%s (%s)", node.type or "Element", node.id or "")
        if node.text and node.text ~= "" then
            local prev = node.text:sub(1, 14)
            if #node.text > 14 then prev = prev .. ".." end
            title = string.format("%s: %q", title, prev)
        end
        local treeNode = {
            text = title,
            nodeId = node.id,
            expanded = true
        }
        if node.children and #node.children > 0 then
            treeNode.children = {}
            for _, ch in ipairs(node.children) do
                treeNode.children[#treeNode.children + 1] = buildTreeNodes(ch)
            end
        end
        return treeNode
    end

    local function clearElement(el)
        for i = #el.children, 1, -1 do
            local child = el.children[i]
            if child ~= el._barV and child ~= el._barH then
                child:destroy()
            end
        end
    end

    rebuildTree = function()
        local treeData = { buildTreeNodes(doc) }
        treeView:setNodes(treeData)
        countLabel:setText(string.format("%d elements", countElements(doc)), false)
    end

    rebuildPreview = function()
        clearElement(previewHolder)
        local built, newRefs = GUI.build(deepCopy(doc))
        previewRoot = built
        refs = newRefs or {}
        previewHolder:add(built)

        if mode == "edit" then
            selOverlay.visible = true
            selOverlay.hittable = true
        else
            selOverlay.visible = false
            selOverlay.hittable = false
        end
    end

    selectNode = function(id)
        selectedId = id
        rebuildInspector()
        local node = UIBuilder.findNode(doc, id)
        if node then
            say(string.format("Selected: %s#%s", node.type or "Element", node.id or ""))
        end
    end

    rebuildInspector = function()
        clearElement(propScroll)
        if not selectedId then
            propScroll:add(GUI.Label.new({
                text = "No element selected.\nClick a component on the canvas or tree to edit its properties.",
                wrap = true,
                layoutProps = { height = "auto" },
                style = { fg = "@textDisabled" }
            }))
            return
        end

        local node, parent = UIBuilder.findNode(doc, selectedId)
        if not node then return end

        local function addFieldRow(label, widget)
            local row = propScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
            row:setLayout("flex", { direction = "row", gap = 8, align = "center" })
            row:add(GUI.Label.new({ text = label, layoutProps = { width = 75, height = "auto" } }))
            widget.layoutProps = widget.layoutProps or { grow = 1, height = 24 }
            row:add(widget)
            return widget
        end

        -- Header
        local head = propScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
        head:setLayout("flex", { direction = "row", gap = 6, align = "center" })
        head:add(GUI.Label.new({ text = (node.type or "Widget") .. " Properties", layoutProps = { grow = 1, height = "auto" }, style = { fg = "@heading" } }))
        propScroll:add(GUI.Separator.new())

        -- ID
        local idInput = GUI.TextInput.new({ text = node.id or "", layoutProps = { grow = 1, height = 24 } })
        idInput:on("submit", function(ev)
            local newId = ev.text:gsub("%s+", "")
            if newId ~= "" and newId ~= node.id then
                pushUndo()
                node.id = newId
                selectedId = newId
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
            end
        end)
        addFieldRow("ID", idInput)

        -- Text Property
        local hasText = node.text ~= nil or (node.type == "Button" or node.type == "Label" or node.type == "Checkbox" or node.type == "Radio" or node.type == "Toggle" or node.type == "RichText")
        if hasText then
            node.text = node.text or "Label"
            local txtInput = GUI.TextInput.new({ text = node.text, layoutProps = { grow = 1, height = 24 } })
            txtInput:on("change", function(ev)
                node.text = ev.text
                if refs[node.id] and refs[node.id].setText then
                    refs[node.id]:setText(ev.text, false)
                else
                    rebuildPreview()
                end
                rebuildTree()
            end)
            addFieldRow("Text", txtInput)
        end

        -- Placeholder
        if node.type == "TextInput" or node.placeholder ~= nil then
            node.placeholder = node.placeholder or ""
            local phInput = GUI.TextInput.new({ text = node.placeholder, layoutProps = { grow = 1, height = 24 } })
            phInput:on("change", function(ev)
                node.placeholder = ev.text
                if refs[node.id] then refs[node.id].placeholder = ev.text end
            end)
            addFieldRow("Placeholder", phInput)
        end

        -- Dimensions (Width & Height)
        local dimRow = propScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        dimRow:setLayout("flex", { direction = "row", gap = 8, align = "center" })
        dimRow:add(GUI.Label.new({ text = "Width / H", layoutProps = { width = 75, height = "auto" } }))
        local wBox = dimRow:add(GUI.SpinBox.new({ value = tonumber(node.w) or 0, min = 0, max = 2000, step = 10, layoutProps = { grow = 1, height = 24 } }))
        local hBox = dimRow:add(GUI.SpinBox.new({ value = tonumber(node.h) or 0, min = 0, max = 2000, step = 10, layoutProps = { grow = 1, height = 24 } }))
        wBox:on("change", function(ev)
            node.w = ev.value > 0 and ev.value or nil
            rebuildPreview()
        end)
        hBox:on("change", function(ev)
            node.h = ev.value > 0 and ev.value or nil
            rebuildPreview()
        end)

        -- Flex Grow
        node.layoutProps = node.layoutProps or {}
        local growBox = GUI.SpinBox.new({ value = node.layoutProps.grow or 0, min = 0, max = 10, step = 1, layoutProps = { grow = 1, height = 24 } })
        growBox:on("change", function(ev)
            node.layoutProps.grow = ev.value > 0 and ev.value or nil
            rebuildPreview()
        end)
        addFieldRow("Flex Grow", growBox)

        -- Slider / SpinBox / ProgressBar Controls
        if node.type == "Slider" or node.type == "SpinBox" or node.type == "ProgressBar" then
            propScroll:add(GUI.Separator.new())
            local minBox = GUI.SpinBox.new({ value = node.min or 0, min = -1000, max = 1000, step = 1, layoutProps = { grow = 1, height = 24 } })
            minBox:on("change", function(ev) node.min = ev.value; rebuildPreview() end)
            addFieldRow("Min", minBox)

            local maxBox = GUI.SpinBox.new({ value = node.max or 100, min = -1000, max = 1000, step = 1, layoutProps = { grow = 1, height = 24 } })
            maxBox:on("change", function(ev) node.max = ev.value; rebuildPreview() end)
            addFieldRow("Max", maxBox)

            local valBox = GUI.SpinBox.new({ value = node.value or 0, min = -1000, max = 1000, step = 1, layoutProps = { grow = 1, height = 24 } })
            valBox:on("change", function(ev) node.value = ev.value; rebuildPreview() end)
            addFieldRow("Value", valBox)

            if node.type == "Slider" then
                local orientDD = GUI.Dropdown.new({
                    options = { "horizontal", "vertical" },
                    selected = (node.orientation == "vertical") and 2 or 1,
                    layoutProps = { grow = 1, height = 24 }
                })
                orientDD:on("change", function(ev)
                    node.orientation = ev.item
                    if ev.item == "vertical" and (not node.h or node.h < 50) then
                        node.h = 110; node.w = 24
                    elseif ev.item == "horizontal" and node.w and node.w < 50 then
                        node.w = 120; node.h = 24
                    end
                    rebuildPreview()
                    rebuildInspector()
                end)
                addFieldRow("Orientation", orientDD)
            end
        end

        -- Checkbox / Toggle state
        if node.type == "Checkbox" or node.type == "Toggle" or node.type == "Radio" then
            local chk = GUI.Checkbox.new({ text = "Initial Checked State", checked = node.checked == true, layoutProps = { height = 24 } })
            chk:on("change", function(ev)
                node.checked = ev.value
                rebuildPreview()
            end)
            propScroll:add(chk)
        end

        -- Container Layout Options
        local isContainer = node.type == "Container" or node.type == "VBox" or node.type == "HBox" or node.type == "Panel" or node.type == "ScrollBox"
        if isContainer then
            propScroll:add(GUI.Separator.new())
            propScroll:add(GUI.Label.new({ text = "Container Layout", layoutProps = { height = "auto" }, style = { fg = "@accent" } }))

            node.layout = node.layout or { type = "flex" }
            local gapBox = GUI.SpinBox.new({ value = node.layout.gap or node.gap or 8, min = 0, max = 80, step = 2, layoutProps = { grow = 1, height = 24 } })
            gapBox:on("change", function(ev)
                node.gap = ev.value
                node.layout.gap = ev.value
                rebuildPreview()
            end)
            addFieldRow("Gap", gapBox)

            local padBox = GUI.SpinBox.new({ value = node.layout.padding or node.padding or 8, min = 0, max = 80, step = 2, layoutProps = { grow = 1, height = 24 } })
            padBox:on("change", function(ev)
                node.padding = ev.value
                node.layout.padding = ev.value
                rebuildPreview()
            end)
            addFieldRow("Padding", padBox)

            local dirDD = GUI.Dropdown.new({
                options = { "column", "row" },
                selected = ((node.layout and node.layout.direction == "row") or node.type == "HBox") and 2 or 1,
                layoutProps = { grow = 1, height = 24 }
            })
            dirDD:on("change", function(ev)
                node.layout.direction = ev.item
                rebuildPreview()
            end)
            addFieldRow("Direction", dirDD)
        end

        -- Action Buttons (Duplicate, Move, Delete)
        propScroll:add(GUI.Separator.new())
        local actRow = propScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        actRow:setLayout("flex", { direction = "row", gap = 6 })

        local dupBtn = actRow:add(GUI.Button.new({ text = "📋 Duplicate", layoutProps = { grow = 1, height = 26 } }))
        dupBtn:on("action", function()
            pushUndo()
            local clone = UIBuilder.duplicateNode(doc, selectedId)
            if clone then
                selectedId = clone.id
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                say("Duplicated " .. clone.id)
            end
        end)

        if parent then
            local delBtn = actRow:add(GUI.Button.new({ text = "🗑 Delete", layoutProps = { grow = 1, height = 26 }, style = { fg = { 1, 0.4, 0.4 } } }))
            delBtn:on("action", function()
                pushUndo()
                UIBuilder.removeNode(doc, selectedId)
                selectedId = parent.id
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                say("Deleted element")
            end)

            local moveRow = propScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = 26 } }))
            moveRow:setLayout("flex", { direction = "row", gap = 6 })
            local upBtn = moveRow:add(GUI.Button.new({ text = "▲ Move Up", layoutProps = { grow = 1, height = 24 } }))
            local downBtn = moveRow:add(GUI.Button.new({ text = "▼ Move Down", layoutProps = { grow = 1, height = 24 } }))
            upBtn:on("action", function()
                pushUndo()
                UIBuilder.moveNode(doc, selectedId, -1)
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
            end)
            downBtn:on("action", function()
                pushUndo()
                UIBuilder.moveNode(doc, selectedId, 1)
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
            end)
        end
    end

    -- -------------------------------------------------------------------------
    -- Export & Code Preview Window
    -- -------------------------------------------------------------------------

    local function showCodeExport()
        local win = gui:createWindow({
            title = "Export UI Code",
            x = math.floor((gui.root.w - 640) / 2),
            y = math.floor((gui.root.h - 500) / 2),
            w = 640,
            h = 500,
            modal = true
        })
        win:setLayout("flex", { direction = "column", gap = 8, padding = 12 })

        local tabs = win:add(GUI.Tabs.new({
            tabs = {
                { title = "Lua DSL Code" },
                { title = "JSON Spec" },
            },
            layoutProps = { grow = 1 }
        }))

        -- Lua Tab
        local luaTab = assert(tabs:getContent(1))
        luaTab:setLayout("flex", { direction = "column", gap = 8 })
        local luaCode = "-- Generated by love-gui UI Builder\nlocal GUI = require(\"love-gui\")\n\nlocal root, refs = GUI.build(" .. UIBuilder.toLua(doc) .. ")\n"
        local luaEd = luaTab:add(GUI.CodeEditor.new({ language = "lua", text = luaCode, layoutProps = { grow = 1 } }))
        local copyLuaBtn = luaTab:add(GUI.Button.new({ text = "Copy Lua to Clipboard", layoutProps = { height = 28 } }))
        copyLuaBtn:on("action", function()
            if love.system and love.system.setClipboardText then
                love.system.setClipboardText(luaEd:getText())
            end
            say("Lua code copied to clipboard!")
        end)

        -- JSON Tab
        local jsonTab = assert(tabs:getContent(2))
        jsonTab:setLayout("flex", { direction = "column", gap = 8 })
        local jsonCode = JSON.encode(doc, true)
        local jsonEd = jsonTab:add(GUI.CodeEditor.new({ language = "json", text = jsonCode, layoutProps = { grow = 1 } }))
        local jsonBtns = jsonTab:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        jsonBtns:setLayout("flex", { direction = "row", gap = 8 })

        local copyJsonBtn = jsonBtns:add(GUI.Button.new({ text = "Copy JSON", layoutProps = { grow = 1, height = 28 } }))
        copyJsonBtn:on("action", function()
            if love.system and love.system.setClipboardText then
                love.system.setClipboardText(jsonEd:getText())
            end
            say("JSON copied to clipboard!")
        end)

        local applyJsonBtn = jsonBtns:add(GUI.Button.new({ text = "Apply & Import JSON", layoutProps = { grow = 1, height = 28 } }))
        applyJsonBtn:on("action", function()
            local parsed, err = UIBuilder.fromJSON(jsonEd:getText())
            if parsed then
                pushUndo()
                doc = parsed
                selectedId = doc.id
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                win:close()
                say("Layout imported successfully!")
            else
                say("Error parsing JSON: " .. tostring(err))
            end
        end)

        local closeBtn = win:add(GUI.Button.new({ text = "Close", layoutProps = { height = 28 } }))
        closeBtn:on("action", function() win:close() end)
    end

    codeBtn:on("action", showCodeExport)

    -- Keyboard Shortcuts
    gui.keyboard:bind("ctrl+z", doUndo)
    gui.keyboard:bind("ctrl+y", doRedo)
    gui.keyboard:bind("ctrl+e", showCodeExport)
    gui.keyboard:bind("ctrl+p", function()
        mode = (mode == "edit") and "preview" or "edit"
        updateModeButtons()
        rebuildPreview()
        say("Mode toggled: " .. mode)
    end)

    -- Initial render
    rebuildPreview()
    rebuildTree()
    rebuildInspector()

    function app:resize(w, h)
        self:setSize(w, h)
    end

    app.builder = {
        getDoc = function() return doc end,
        setDoc = function(newDoc)
            doc = deepCopy(newDoc)
            selectedId = doc.id
            rebuildPreview()
            rebuildTree()
            rebuildInspector()
        end,
        getSelectedId = function() return selectedId end,
        selectNode = selectNode,
        rebuildPreview = rebuildPreview,
    }

    if opts.window then
        local win = gui:createWindow({
            title = "love-gui UI Builder",
            x = opts.window.x or 40,
            y = opts.window.y or 40,
            w = opts.window.w or 920,
            h = opts.window.h or 620
        })
        win:setLayout("flex", { direction = "column", gap = 0 })
        win:add(app)
        win.builder = app.builder
        return win
    end

    return app
end

return UIBuilder
