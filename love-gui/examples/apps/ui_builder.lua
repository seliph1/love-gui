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

local CONTAINER_TYPES = {
    Container = true,
    VBox = true,
    HBox = true,
    Panel = true,
    ScrollBox = true,
    Grid = true,
    Tabs = true,
    Accordion = true,
    ListView = true,
}

local function isContainerNode(node)
    if not node then return false end
    if CONTAINER_TYPES[node.type] then return true end
    if node.children ~= nil then return true end
    return false
end

local function getContainerLayoutType(node)
    if not node then return "flex" end
    if type(node.layout) == "table" and node.layout.type then
        return tostring(node.layout.type):lower()
    elseif type(node.layout) == "string" then
        return tostring(node.layout):lower()
    elseif node.columns or node.rows then
        return "grid"
    elseif node.type == "Grid" then
        return "grid"
    end
    return "flex"
end

function UIBuilder.createEmptyDoc()
    return {
        type = "Container", id = "empty_panel", w = 640, h = 480,
        style = { bg = "@surface" },
        layout = { type = "flex", direction = "column", gap = 10, padding = 16 },
        children = {},
    }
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
    { category = "Containers & Layout", items = {
        { label = "VBox (Column)", type = "VBox", tooltip = "Vertical flex layout: stacks elements vertically.",
          spec = { type = "VBox", gap = 8, padding = 8, layoutProps = { grow = 1 }, children = {} } },
        { label = "HBox (Row)", type = "HBox", tooltip = "Horizontal flex layout: arranges elements side by side.",
          spec = { type = "HBox", gap = 8, padding = 8, layoutProps = { height = 36 }, children = {} } },
        { label = "Grid Layout", type = "Grid", tooltip = "Multi-column grid container with automatic or manual cell placement.",
          spec = { type = "Container", layout = { type = "grid", columns = { "1fr", "1fr" }, gap = 8, padding = 8 }, layoutProps = { grow = 1 }, children = {} } },
        { label = "Absolute Canvas", type = "Container", tooltip = "Coordinate-based layout: elements use exact X, Y positions.",
          spec = { type = "Container", layout = { type = "absolute" }, w = 320, h = 220, style = { bg = "@surfaceElevated" }, children = {} } },
        { label = "Anchored Box", type = "Container", tooltip = "Edge-anchored layout: elements pin to container boundaries.",
          spec = { type = "Container", layout = { type = "anchors", padding = 8 }, layoutProps = { grow = 1 }, children = {} } },
        { label = "Panel", type = "Panel", tooltip = "Opaque container panel with background and border.",
          spec = { type = "Panel", gap = 8, padding = 12, layoutProps = { grow = 1 }, children = {} } },
        { label = "ScrollBox", type = "ScrollBox", tooltip = "Scrollable container that shows scrollbars on content overflow.",
          spec = { type = "ScrollBox", layoutProps = { grow = 1 }, children = {} } },
        { label = "Tabs", type = "Tabs", tooltip = "Multi-page tabbed interface.",
          spec = { type = "Tabs", layoutProps = { grow = 1, height = 150 }, tabs = { { title = "Tab 1", children = {} }, { title = "Tab 2", children = {} } } } },
        { label = "Accordion", type = "Accordion", tooltip = "Collapsible accordion sections container.",
          spec = { type = "Accordion", layoutProps = { grow = 1, height = 160 }, sections = { { title = "Section 1", open = true, children = {} }, { title = "Section 2", open = false, children = {} } } } },
    }},
    { category = "Basic Controls", items = {
        { label = "Button", type = "Button", tooltip = "Standard clickable push button.",
          spec = { type = "Button", text = "New Button", w = 110, h = 30 } },
        { label = "ImageButton", type = "ImageButton", tooltip = "Clickable icon or image button.",
          spec = { type = "ImageButton", text = "Icon Button", icon = "check", w = 120, h = 30 } },
        { label = "Checkbox", type = "Checkbox", tooltip = "Two-state toggle checkbox with label.",
          spec = { type = "Checkbox", text = "Checkbox", checked = false, layoutProps = { height = "auto" } } },
        { label = "Radio", type = "Radio", tooltip = "Radio button belonging to a mutually exclusive group.",
          spec = { type = "Radio", text = "Radio option", group = "group1", layoutProps = { height = "auto" } } },
        { label = "Toggle Switch", type = "Toggle", tooltip = "Sliding on/off feature switch.",
          spec = { type = "Toggle", text = "Toggle feature", checked = true, layoutProps = { height = "auto" } } },
        { label = "Slider (Horizontal)", type = "Slider", tooltip = "Horizontal continuous numeric range slider.",
          spec = { type = "Slider", orientation = "horizontal", min = 0, max = 100, value = 50, layoutProps = { height = "auto" } } },
        { label = "Slider (Vertical)", type = "Slider", tooltip = "Vertical continuous numeric range slider.",
          spec = { type = "Slider", orientation = "vertical", min = 0, max = 100, value = 50, w = 24, h = 100 } },
        { label = "Dial (Knob)", type = "Dial", tooltip = "Rotary angle/value knob with center readout.",
          spec = { type = "Dial", min = 0, max = 100, value = 40, size = 52, showValue = true, layoutProps = { width = 52, height = 52 } } },
        { label = "Stepper", type = "Stepper", tooltip = "Numeric stepper with minus and plus buttons.",
          spec = { type = "Stepper", min = 0, max = 100, value = 5, step = 1, layoutProps = { height = 28 } } },
        { label = "SpinBox", type = "SpinBox", tooltip = "Numeric input box with up/down arrows.",
          spec = { type = "SpinBox", min = 0, max = 100, step = 1, value = 10, layoutProps = { height = 26 } } },
        { label = "ProgressBar", type = "ProgressBar", tooltip = "Horizontal fill bar displaying progress.",
          spec = { type = "ProgressBar", min = 0, max = 100, value = 60, layoutProps = { height = 16 } } },
        { label = "Badge", type = "Badge", tooltip = "Status, count or category pill badge.",
          spec = { type = "Badge", text = "Badge", variant = "primary", layoutProps = { height = "auto" } } },
        { label = "Separator", type = "Separator", tooltip = "Visual divider line (horizontal or vertical).",
          spec = { type = "Separator", layoutProps = { height = 2 } } },
    }},
    { category = "Text & Input", items = {
        { label = "Label", type = "Label", tooltip = "Static text label with alignment and wrapping.",
          spec = { type = "Label", text = "Sample Text", layoutProps = { height = "auto" } } },
        { label = "TextInput", type = "TextInput", tooltip = "Single-line text entry field.",
          spec = { type = "TextInput", placeholder = "Type here...", layoutProps = { height = 28 } } },
        { label = "TextArea", type = "TextArea", tooltip = "Multi-line text editor with scrollbars.",
          spec = { type = "TextArea", text = "Line 1\nLine 2", rows = 3, layoutProps = { height = 65 } } },
        { label = "RichText", type = "RichText", tooltip = "Rich text supporting BBCode formatting tags.",
          spec = { type = "RichText", text = "Hello [color=#44bbff]World[/color]!", layoutProps = { height = "auto" } } },
        { label = "Markdown", type = "Markdown", tooltip = "Rendered Markdown viewer (headers, lists, links).",
          spec = { type = "Markdown", text = "# Heading\n* Bullet item\n* Second item", layoutProps = { height = 80 } } },
        { label = "CodeEditor", type = "CodeEditor", tooltip = "Syntax-highlighted code editor.",
          spec = { type = "CodeEditor", text = "-- Lua snippet\nlocal x = 42\nprint(x)", language = "lua", layoutProps = { height = 100 } } },
    }},
    { category = "Data & Selection", items = {
        { label = "Dropdown", type = "Dropdown", tooltip = "Popup menu single-item selector.",
          spec = { type = "Dropdown", options = { "Option 1", "Option 2", "Option 3" }, selected = 1, layoutProps = { height = 28 } } },
        { label = "ComboBox", type = "ComboBox", tooltip = "Editable text box with dropdown autocomplete.",
          spec = { type = "ComboBox", options = { "Option 1", "Option 2", "Option 3" }, value = "Option 1", layoutProps = { height = 28 } } },
        { label = "List", type = "List", tooltip = "Vertical selectable list of items.",
          spec = { type = "List", items = { "Item One", "Item Two", "Item Three" }, layoutProps = { height = 80 } } },
        { label = "Table", type = "Table", tooltip = "Multi-column data table with sortable columns.",
          spec = { type = "Table", columns = { { title = "Name", key = "name", width = 120 }, { title = "Role", key = "role", width = 100 } }, rows = { { name = "Alice", role = "Admin" }, { name = "Bob", role = "User" } }, layoutProps = { height = 110 } } },
        { label = "Tree", type = "Tree", tooltip = "Hierarchical collapsible tree view.",
          spec = { type = "Tree", nodes = { { text = "Root", children = { { text = "Node A" }, { text = "Node B" } } } }, layoutProps = { height = 100 } } },
        { label = "Breadcrumb", type = "Breadcrumb", tooltip = "Navigation trail breadcrumb bar.",
          spec = { type = "Breadcrumb", items = { "Home", "Settings", "Audio" }, layoutProps = { height = 24 } } },
        { label = "LogView", type = "LogView", tooltip = "Timestamped scrolling console log monitor.",
          spec = { type = "LogView", layoutProps = { height = 80 } } },
        { label = "Console", type = "Console", tooltip = "Interactive terminal command line console.",
          spec = { type = "Console", prompt = "> ", layoutProps = { height = 90 } } },
    }},
    { category = "Bars & Menus", items = {
        { label = "Toolbar", type = "Toolbar", tooltip = "Action button bar with icons and separators.",
          spec = { type = "Toolbar", items = { { id = "new", text = "New" }, { id = "save", text = "Save" }, { separator = true }, { id = "help", text = "Help" } }, layoutProps = { height = 36 } } },
        { label = "StatusBar", type = "StatusBar", tooltip = "Bottom application status bar with segments.",
          spec = { type = "StatusBar", segments = { { id = "s1", text = "Status: OK" }, { id = "s2", text = "Ready", align = "right" } }, layoutProps = { height = 24 } } },
        { label = "MenuBar", type = "MenuBar", tooltip = "Top-level application dropdown menu bar.",
          spec = { type = "MenuBar", items = { { title = "File", items = { { text = "Open" }, { text = "Save" } } }, { title = "Edit", items = { { text = "Undo" }, { text = "Redo" } } } }, layoutProps = { height = 28 } } },
    }},
    { category = "Media & Visuals", items = {
        { label = "Image", type = "Image", tooltip = "Static image display element.",
          spec = { type = "Image", layoutProps = { width = 64, height = 64 } } },
        { label = "Canvas", type = "Canvas", tooltip = "Custom procedural rendering canvas.",
          spec = { type = "Canvas", layoutProps = { width = 120, height = 80 } } },
    }},
    { category = "Touch & Game Controls", items = {
        { label = "Joystick", type = "Joystick", tooltip = "On-screen virtual thumbstick for analog control.",
          spec = { type = "Joystick", radius = 40, layoutProps = { width = 90, height = 90 } } },
        { label = "DPad", type = "DPad", tooltip = "4-way / 8-way directional pad controller.",
          spec = { type = "DPad", radius = 40, layoutProps = { width = 90, height = 90 } } },
        { label = "TouchButton", type = "TouchButton", tooltip = "Large touch-friendly action button.",
          spec = { type = "TouchButton", text = "A", radius = 24, layoutProps = { width = 50, height = 50 } } },
        { label = "TouchSlider", type = "TouchSlider", tooltip = "Finger-friendly touch value slider.",
          spec = { type = "TouchSlider", min = 0, max = 100, value = 50, orientation = "horizontal", layoutProps = { height = 36 } } },
    }},
}

UIBuilder.PRESETS = {
    {
        name = "Empty Panel",
        spec = UIBuilder.createEmptyDoc()
    },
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
    },
    {
        name = "Grid Dashboard",
        spec = {
            type = "Container", id = "grid_dashboard", w = 480, h = 340,
            style = { bg = "@surface" },
            layout = { type = "grid", columns = { "1fr", "1fr" }, gap = 12, padding = 16 },
            children = {
                {
                    type = "Panel", id = "card_cpu", gap = 6, padding = 10,
                    layoutProps = { col = 1, row = 1 },
                    children = {
                        { type = "Label", id = "cpu_title", text = "CPU Usage", style = { fg = "@heading" } },
                        { type = "ProgressBar", id = "cpu_bar", min = 0, max = 100, value = 42, layoutProps = { height = 14 } },
                        { type = "Label", id = "cpu_stat", text = "42% (8 Cores active)", layoutProps = { height = "auto" } }
                    }
                },
                {
                    type = "Panel", id = "card_mem", gap = 6, padding = 10,
                    layoutProps = { col = 2, row = 1 },
                    children = {
                        { type = "Label", id = "mem_title", text = "Memory Usage", style = { fg = "@heading" } },
                        { type = "ProgressBar", id = "mem_bar", min = 0, max = 100, value = 68, layoutProps = { height = 14 } },
                        { type = "Label", id = "mem_stat", text = "10.8 GB / 16.0 GB", layoutProps = { height = "auto" } }
                    }
                },
                {
                    type = "Panel", id = "card_tasks", gap = 8, padding = 10,
                    layoutProps = { col = 1, row = 2, colSpan = 2, grow = 1 },
                    children = {
                        { type = "Label", id = "tasks_title", text = "Active Tasks", style = { fg = "@heading" } },
                        { type = "List", id = "tasks_list", items = { "Renderer thread: 60 FPS", "Asset loader: Idle", "Audio engine: Streaming" }, layoutProps = { height = 75 } }
                    }
                },
                {
                    type = "HBox", id = "dash_btns", gap = 8, layoutProps = { col = 1, row = 3, colSpan = 2, height = 30 },
                    children = {
                        { type = "Button", id = "btn_refresh", text = "Refresh Stats", layoutProps = { grow = 1 } },
                        { type = "Button", id = "btn_settings", text = "Settings", w = 90 }
                    }
                }
            }
        }
    },
    {
        name = "Anchored HUD",
        spec = {
            type = "Container", id = "anchors_hud", w = 500, h = 340,
            style = { bg = { 0.08, 0.1, 0.14, 1 } },
            layout = { type = "anchors", padding = 12 },
            children = {
                {
                    type = "Panel", id = "player_hud", padding = 8, gap = 4,
                    w = 160, h = 60,
                    layoutProps = { anchors = { left = 12, top = 12 } },
                    children = {
                        { type = "Label", id = "p_name", text = "Player: Hero", style = { fg = "@heading" } },
                        { type = "ProgressBar", id = "hp_bar", min = 0, max = 100, value = 85, layoutProps = { height = 12 } }
                    }
                },
                {
                    type = "Panel", id = "minimap_box", padding = 6,
                    w = 120, h = 90,
                    layoutProps = { anchors = { right = 12, top = 12 } },
                    children = {
                        { type = "Label", id = "lbl_map", text = "RADAR MAP", align = "center", style = { fg = "@accent" } }
                    }
                },
                {
                    type = "HBox", id = "bottom_bar", gap = 8, align = "center",
                    h = 42,
                    layoutProps = { anchors = { left = 12, right = 12, bottom = 12 } },
                    children = {
                        { type = "Button", id = "btn_inv", text = "Inventory [I]", layoutProps = { grow = 1 } },
                        { type = "Button", id = "btn_skills", text = "Skills [K]", layoutProps = { grow = 1 } },
                        { type = "Button", id = "btn_menu", text = "Menu [Esc]", w = 90 }
                    }
                }
            }
        }
    },
    {
        name = "Absolute Canvas",
        spec = {
            type = "Container", id = "absolute_canvas", w = 480, h = 320,
            style = { bg = { 0.1, 0.12, 0.16, 1 } },
            layout = { type = "absolute" },
            children = {
                { type = "Label", id = "abs_title", x = 20, y = 16, w = 220, h = 24, text = "Absolute Canvas Mode", style = { fg = "@heading" } },
                { type = "Button", id = "abs_btn1", x = 20, y = 50, w = 120, h = 32, text = "Positioned A" },
                { type = "Button", id = "abs_btn2", x = 150, y = 50, w = 120, h = 32, text = "Positioned B" },
                { type = "Panel", id = "abs_card", x = 20, y = 100, w = 260, h = 130, padding = 10, gap = 8,
                  layout = { type = "flex", direction = "column" },
                  children = {
                      { type = "Label", id = "card_lbl", text = "Nested Flex Inside Absolute", style = { fg = "@accent" } },
                      { type = "TextInput", id = "abs_input", placeholder = "Edit in place..." },
                      { type = "Slider", id = "abs_slider", min = 0, max = 100, value = 70 }
                  }
                },
                { type = "Dial", id = "abs_dial", x = 320, y = 90, w = 80, h = 80, min = 0, max = 100, value = 55, size = 64, showValue = true }
            }
        }
    }
}

---------------------------------------------------------------------------
-- Pure Model Manipulation Functions
---------------------------------------------------------------------------

local function paletteSpec(typeName)
    for _, cat in ipairs(UIBuilder.PALETTE) do
        for _, item in ipairs(cat.items) do
            if item.type == typeName then return item.spec end
        end
    end
end

local function specValue(spec, key)
    local cur = spec
    for part in key:gmatch("[^.]+") do
        if type(cur) ~= "table" then return nil end
        cur = cur[part]
    end
    return cur
end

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
    if node.tabs then
        for i, tab in ipairs(node.tabs) do
            if type(tab) == "table" then
                if tab.id == id then return tab, node, i end
                if tab.children then
                    for ci, ch in ipairs(tab.children) do
                        local found, p, idx = UIBuilder.findNode(ch, id, tab, ci)
                        if found then return found, p, idx end
                    end
                end
            end
        end
    end
    if node.sections then
        for i, sec in ipairs(node.sections) do
            if type(sec) == "table" then
                if sec.id == id then return sec, node, i end
                if sec.children then
                    for ci, ch in ipairs(sec.children) do
                        local found, p, idx = UIBuilder.findNode(ch, id, sec, ci)
                        if found then return found, p, idx end
                    end
                end
            end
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
        if isContainerNode(target) then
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

    local destLayoutType = getContainerLayoutType(dest)
    if destLayoutType == "absolute" then
        if clone.x == nil then
            clone.x = 20 + ((#dest.children % 10) * 16)
        end
        if clone.y == nil then
            clone.y = 20 + ((#dest.children % 10) * 16)
        end
        if clone.w == nil then
            clone.w = (paletteSpec and paletteSpec(clone.type) and paletteSpec(clone.type).w) or 110
        end
        if clone.h == nil then
            clone.h = (paletteSpec and paletteSpec(clone.type) and paletteSpec(clone.type).h) or 30
        end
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
    if clone.x ~= nil and clone.y ~= nil then
        clone.x = clone.x + 20
        clone.y = clone.y + 20
    end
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
        if next(val) == nil then return "{}" end
        local isArray = true
        local count = 0
        for k in pairs(val) do
            count = count + 1
            if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
                isArray = false
                break
            end
        end
        if isArray and #val ~= count then isArray = false end

        if isArray then
            local allSimple = true
            for _, v in ipairs(val) do
                if type(v) == "table" then allSimple = false break end
            end
            if allSimple and #val <= 4 then
                local parts = {}
                for _, v in ipairs(val) do parts[#parts + 1] = UIBuilder.toLua(v, 0) end
                return "{ " .. table.concat(parts, ", ") .. " }"
            end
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
                local order = { type = 1, id = 2, text = 3, x = 4, y = 5, w = 6, h = 7, layout = 8, layoutProps = 9, children = 99 }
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
-- Inspector Schemas (property grid of the selected node, one per widget type)
---------------------------------------------------------------------------

local ALIGNMENTS = { "start", "center", "end", "stretch" }
local JUSTIFICATIONS = { "start", "center", "end", "between", "around" }

-- Gap, padding, alignment... live in the node itself (VBox/HBox/Panel shorthands) and, once it exists, in its
-- `layout` table. Reads prefer the table; writes go to both so the DSL sees the value in either form.
local function layoutField(key, def)
    def.key = key
    def.get = function(node)
        local layout = node.layout
        if type(layout) == "table" and layout[key] ~= nil then return layout[key] end
        return node[key]
    end
    def.set = function(node, v)
        node[key] = v
        if type(node.layout) == "table" then node.layout[key] = v end
    end
    return def
end

---Hooks of the running builder that the schemas need (all optional).
---@class GUI.BuilderSchemaEnv
---@field getDoc? fun(): table
---@field getElement? fun(id: string): GUI.Element|nil
---@field actions? table[]                          # buttons of the "Actions" category

---Builds the inspector schema for nodes of `typeName`.
---@param typeName string
---@param env? GUI.BuilderSchemaEnv
---@return table schema
function UIBuilder.schemaFor(typeName, env)
    env = env or {}
    local spec = paletteSpec(typeName)
    local schema = {}

    -- `default` comes from the palette spec of the type unless given
    local function add(category, key, def)
        def.key, def.category = key, category
        if def.default == nil and spec then def.default = specValue(spec, key) end
        schema[#schema + 1] = def
        return def
    end

    add("Identity", "id", {
        type = "string", revert = false, tooltip = "Unique name used by refs and by the exported code.",
        validate = function(v, node)
            v = v:gsub("%s+", "")
            if v == "" then return nil, "The id cannot be empty." end
            local other = env.getDoc and UIBuilder.findNode(env.getDoc(), v)
            if other and other ~= node then return nil, "Another element already uses this id." end
            return v
        end,
    })
    add("Identity", "type", { type = "info", label = "Type", get = function() return typeName end })
    add("Identity", "renderedSize", { type = "info", label = "Rendered size", get = function(node)
        local el = env.getElement and env.getElement(node.id)
        if not el or el:isDestroyed() then return "" end
        return string.format("%d x %d", el.w, el.h)
    end })

    local t = typeName
    local isContainer = isContainerNode({ type = t })

    -- Widget-specific properties, under a category named after the type
    local hasText = t == "Label" or t == "Button" or t == "Checkbox" or t == "Radio" or t == "Toggle" or t == "Badge" or t == "TouchButton"
    if t == "RichText" or t == "TextArea" or t == "Markdown" or t == "CodeEditor" then
        add(t, "text", { type = "text", rows = (t == "RichText" or t == "TextArea") and 3 or 5 })
    elseif hasText then
        add(t, "text", { type = "string" })
    end
    if t == "Label" then
        add(t, "align", { type = "enum", options = { "left", "center", "right" }, default = "left", optional = true })
        add(t, "wrap", { type = "bool", optional = true, default = false })
    end
    if t == "Checkbox" or t == "Radio" or t == "Toggle" then
        add(t, "checked", { type = "bool", text = "Initially on", default = false, optional = true })
    end
    if t == "Radio" then add(t, "group", { type = "string" }) end
    if t == "Button" or t == "ImageButton" then
        add(t, "icon", { type = "string", optional = true, tooltip = "Icon name from GUI.Icons (e.g. 'check', 'gear')." })
    end
    if t == "ImageButton" then
        add(t, "image", { type = "string", optional = true, placeholder = "assets/image.png" })
    end
    if t == "Slider" or t == "SpinBox" or t == "ProgressBar" or t == "TouchSlider" or t == "Stepper" or t == "Dial" then
        add(t, "min", { type = "int", min = -100000, max = 100000, default = 0 })
        add(t, "max", { type = "int", min = -100000, max = 100000, default = 100 })
        add(t, "value", { type = "int", min = -100000, max = 100000, default = 0 })
    end
    if t == "Slider" or t == "SpinBox" or t == "Stepper" or t == "Dial" then
        add(t, "step", { type = "number", min = 0, step = 0.1, optional = true, default = 1 })
    end
    if t == "Dial" then
        add(t, "startAngle", { type = "int", min = 0, max = 360, default = 135, optional = true })
        add(t, "sweep", { type = "int", min = 10, max = 360, default = 270, optional = true })
        add(t, "showValue", { type = "bool", text = "Show value in center", default = true, optional = true })
    end
    if t == "Badge" then
        add(t, "variant", { type = "enum", options = { "default", "primary", "success", "warning", "danger", "info" }, default = "primary", optional = true })
    end
    if t == "Slider" or t == "TouchSlider" then
        add(t, "orientation", { type = "enum", options = { "horizontal", "vertical" }, default = "horizontal",
            onChange = function(v, node)
                if v == "vertical" and (not node.h or node.h < 50) then
                    node.h, node.w = 110, 24
                elseif v == "horizontal" and node.w and node.w < 50 then
                    node.w, node.h = 120, 24
                end
            end })
    end
    if t == "TextInput" or t == "TextArea" then
        add(t, "placeholder", { type = "string", optional = true })
        add(t, "readOnly", { type = "bool", optional = true, default = false })
    end
    if t == "TextInput" then
        add(t, "password", { type = "bool", optional = true, default = false })
        add(t, "maxLength", { type = "int", min = 0, max = 10000, nilValue = 0, optional = true, tooltip = "0 = no limit." })
    end
    if t == "TextArea" then add(t, "rows", { type = "int", min = 1, max = 50, default = 4, optional = true }) end
    if t == "CodeEditor" then
        add(t, "language", { type = "string", default = "lua", optional = true })
        add(t, "readOnly", { type = "bool", default = false, optional = true })
    end
    if t == "Dropdown" then
        add(t, "options", { type = "stringlist", default = {} })
        add(t, "selected", { type = "int", min = 0, max = 1000, nilValue = 0, optional = true, tooltip = "Index of the initial option (0 = none)." })
    end
    if t == "ComboBox" then
        add(t, "value", { type = "string", optional = true })
        add(t, "options", { type = "stringlist", default = {} })
    end
    if t == "List" then add(t, "items", { type = "stringlist", default = {} }) end
    if t == "Breadcrumb" then
        add(t, "items", { type = "stringlist", default = {} })
        add(t, "separator", { type = "string", default = "/", optional = true })
    end
    if t == "LogView" then
        add(t, "autoscroll", { type = "bool", default = true, optional = true })
        add(t, "maxLines", { type = "int", min = 10, max = 5000, default = 500, optional = true })
    end
    if t == "Console" then
        add(t, "prompt", { type = "string", default = "> " })
    end
    if t == "Image" then
        add(t, "image", { type = "string", optional = true, placeholder = "assets/image.png" })
        add(t, "scaleMode", { type = "enum", options = { "fit", "fill", "stretch", "center" }, default = "fit", optional = true })
    end
    if t == "Joystick" then
        add(t, "radius", { type = "int", min = 15, max = 150, default = 40 })
        add(t, "deadzone", { type = "range", min = 0, max = 0.5, step = 0.05, default = 0.1, optional = true })
    end
    if t == "DPad" then
        add(t, "radius", { type = "int", min = 15, max = 150, default = 40 })
        add(t, "diagonal", { type = "bool", text = "Diagonal 8-way", default = false, optional = true })
    end
    if t == "TouchButton" then
        add(t, "shape", { type = "enum", options = { "circle", "rect" }, default = "circle", optional = true })
        add(t, "radius", { type = "int", min = 10, max = 100, default = 24, optional = true })
    end
    if t == "Tabs" then
        add(t, "selected", { type = "int", min = 1, max = 50, default = 1, optional = true })
    end
    if t == "Separator" then add(t, "vertical", { type = "bool", optional = true, default = false }) end

    if isContainer then
        local dirDefault = t == "HBox" and "row" or "column"
        schema[#schema + 1] = {
            key = "direction", category = "Container Layout", type = "enum", options = { "column", "row" }, default = dirDefault,
            get = function(node) return (type(node.layout) == "table" and node.layout.direction) or dirDefault end,
            set = function(node, v)
                node.direction = nil
                node.layout = type(node.layout) == "table" and node.layout or { type = "flex" }
                node.layout.direction = v
            end,
            visible = function(node) return getContainerLayoutType(node) == "flex" end,
        }
        schema[#schema + 1] = {
            key = "layoutType", category = "Container Layout", label = "Layout Engine", type = "enum",
            options = { "flex", "grid", "anchors", "absolute" },
            default = (t == "Grid" and "grid") or "flex",
            get = function(node) return getContainerLayoutType(node) end,
            set = function(node, v)
                node.layout = type(node.layout) == "table" and node.layout or {}
                node.layout.type = v
                if v == "grid" then
                    node.layout.columns = node.layout.columns or { "1fr", "1fr" }
                    node.layout.gap = node.layout.gap or 8
                elseif v == "flex" then
                    node.layout.direction = node.layout.direction or dirDefault
                end
            end,
        }
        schema[#schema + 1] = {
            key = "gridColumns", category = "Container Layout", label = "Columns", type = "string",
            default = "1fr, 1fr",
            tooltip = "e.g. '1fr, 1fr' or '100, 1fr, 2fr' or 'auto, 1fr'.",
            get = function(node)
                local cols = (type(node.layout) == "table" and node.layout.columns) or node.columns
                if type(cols) == "table" then
                    local parts = {}
                    for _, c in ipairs(cols) do parts[#parts + 1] = tostring(c) end
                    return table.concat(parts, ", ")
                elseif cols ~= nil then
                    return tostring(cols)
                end
                return "1fr, 1fr"
            end,
            set = function(node, v)
                node.layout = type(node.layout) == "table" and node.layout or { type = "grid" }
                node.columns = nil
                local list = {}
                for token in tostring(v):gmatch("[^,%s]+") do
                    local num = tonumber(token)
                    list[#list + 1] = num or token
                end
                if #list == 0 then list = { "1fr", "1fr" } end
                node.layout.columns = list
            end,
            visible = function(node) return getContainerLayoutType(node) == "grid" end,
        }
        schema[#schema + 1] = {
            key = "gridRows", category = "Container Layout", label = "Rows", type = "string",
            default = "",
            tooltip = "Optional row tracks, e.g. 'auto, auto' or '36, 1fr'.",
            get = function(node)
                local rows = (type(node.layout) == "table" and node.layout.rows) or node.rows
                if type(rows) == "table" then
                    local parts = {}
                    for _, r in ipairs(rows) do parts[#parts + 1] = tostring(r) end
                    return table.concat(parts, ", ")
                elseif rows ~= nil then
                    return tostring(rows)
                end
                return ""
            end,
            set = function(node, v)
                node.layout = type(node.layout) == "table" and node.layout or { type = "grid" }
                node.rows = nil
                local str = tostring(v or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if str == "" then
                    node.layout.rows = nil
                    return
                end
                local list = {}
                for token in str:gmatch("[^,%s]+") do
                    local num = tonumber(token)
                    list[#list + 1] = num or token
                end
                node.layout.rows = list
            end,
            visible = function(node) return getContainerLayoutType(node) == "grid" end,
        }
        schema[#schema + 1] = layoutField("colGap", {
            category = "Container Layout", label = "Col Gap", type = "int", min = 0, max = 200, optional = true,
            visible = function(node) return getContainerLayoutType(node) == "grid" end,
        })
        schema[#schema + 1] = layoutField("rowGap", {
            category = "Container Layout", label = "Row Gap", type = "int", min = 0, max = 200, optional = true,
            visible = function(node) return getContainerLayoutType(node) == "grid" end,
        })

        local function layoutAdd(key, def)
            def.category = "Container Layout"
            if def.default == nil and spec then def.default = specValue(spec, key) end
            schema[#schema + 1] = layoutField(key, def)
        end
        layoutAdd("gap", {
            type = "int", min = 0, max = 200, optional = true,
            visible = function(node)
                local lt = getContainerLayoutType(node)
                return lt == "flex" or lt == "grid"
            end,
        })
        layoutAdd("padding", {
            type = "int", min = 0, max = 200, optional = true,
            visible = function(node)
                local lt = getContainerLayoutType(node)
                return lt ~= "absolute"
            end,
        })
        layoutAdd("align", {
            type = "enum", options = ALIGNMENTS, optional = true, placeholder = "(default)",
            visible = function(node) return getContainerLayoutType(node) == "flex" end,
        })
        layoutAdd("justify", {
            type = "enum", options = JUSTIFICATIONS, optional = true, placeholder = "(default)",
            visible = function(node) return getContainerLayoutType(node) == "flex" end,
        })
        layoutAdd("wrap", {
            type = "bool", text = "Wrap rows/columns", optional = true, default = false,
            visible = function(node) return getContainerLayoutType(node) == "flex" end,
        })
        add("Container Layout", "overflow", { type = "enum", options = { "visible", "hidden", "auto", "scroll" },
            optional = true, default = t == "ScrollBox" and "auto" or "visible" })
    end

    add("Layout", "w", { type = "int", label = "Width", min = 0, max = 4000, nilValue = 0, optional = true, tooltip = "0 = automatic." })
    add("Layout", "h", { type = "int", label = "Height", min = 0, max = 4000, nilValue = 0, optional = true, tooltip = "0 = automatic." })

    -- Absolute positioning
    add("Layout", "x", { type = "int", label = "Position X", min = -5000, max = 5000, optional = true, default = 0,
        tooltip = "X position in pixels (for absolute containers).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "absolute" or node.x ~= nil
        end,
    })
    add("Layout", "y", { type = "int", label = "Position Y", min = -5000, max = 5000, optional = true, default = 0,
        tooltip = "Y position in pixels (for absolute containers).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "absolute" or node.y ~= nil
        end,
    })

    -- Flex child properties
    add("Layout", "layoutProps.grow", { type = "int", label = "Flex grow", min = 0, max = 10, nilValue = 0, optional = true,
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "flex" or (node.layoutProps and node.layoutProps.grow ~= nil)
        end,
    })
    add("Layout", "layoutProps.shrink", { type = "int", label = "Flex shrink", min = 0, max = 10, nilValue = 1, optional = true,
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "flex" or (node.layoutProps and node.layoutProps.shrink ~= nil)
        end,
    })
    add("Layout", "layoutProps.alignSelf", { type = "enum", label = "Align self", options = ALIGNMENTS, optional = true, placeholder = "(default)",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "flex" or (node.layoutProps and node.layoutProps.alignSelf ~= nil)
        end,
    })

    -- Grid child properties
    add("Layout", "layoutProps.col", { type = "int", label = "Grid col", min = 1, max = 50, optional = true,
        tooltip = "1-based column position in grid.",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.col ~= nil)
        end,
    })
    add("Layout", "layoutProps.row", { type = "int", label = "Grid row", min = 1, max = 100, optional = true,
        tooltip = "1-based row position in grid.",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.row ~= nil)
        end,
    })
    add("Layout", "layoutProps.colSpan", { type = "int", label = "Grid col span", min = 1, max = 20, default = 1, optional = true,
        tooltip = "Number of columns to span.",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.colSpan ~= nil)
        end,
    })
    add("Layout", "layoutProps.rowSpan", { type = "int", label = "Grid row span", min = 1, max = 20, default = 1, optional = true,
        tooltip = "Number of rows to span.",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.rowSpan ~= nil)
        end,
    })
    add("Layout", "layoutProps.halign", { type = "enum", label = "Grid H-Align", options = ALIGNMENTS, optional = true, placeholder = "(stretch)",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.halign ~= nil)
        end,
    })
    add("Layout", "layoutProps.valign", { type = "enum", label = "Grid V-Align", options = ALIGNMENTS, optional = true, placeholder = "(stretch)",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "grid" or (node.layoutProps and node.layoutProps.valign ~= nil)
        end,
    })

    -- Anchors child properties
    add("Layout", "layoutProps.anchors.left", { type = "int", label = "Anchor left", min = -2000, max = 2000, optional = true,
        tooltip = "Distance from left edge (pixels).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "anchors" or (node.layoutProps and node.layoutProps.anchors and node.layoutProps.anchors.left ~= nil)
        end,
    })
    add("Layout", "layoutProps.anchors.top", { type = "int", label = "Anchor top", min = -2000, max = 2000, optional = true,
        tooltip = "Distance from top edge (pixels).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "anchors" or (node.layoutProps and node.layoutProps.anchors and node.layoutProps.anchors.top ~= nil)
        end,
    })
    add("Layout", "layoutProps.anchors.right", { type = "int", label = "Anchor right", min = -2000, max = 2000, optional = true,
        tooltip = "Distance from right edge (pixels).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "anchors" or (node.layoutProps and node.layoutProps.anchors and node.layoutProps.anchors.right ~= nil)
        end,
    })
    add("Layout", "layoutProps.anchors.bottom", { type = "int", label = "Anchor bottom", min = -2000, max = 2000, optional = true,
        tooltip = "Distance from bottom edge (pixels).",
        visible = function(node)
            local p = env.getParent and env.getParent(node.id)
            return not env.getParent or not p or getContainerLayoutType(p) == "anchors" or (node.layoutProps and node.layoutProps.anchors and node.layoutProps.anchors.bottom ~= nil)
        end,
    })

    add("Appearance", "style.bg", { type = "color", label = "Background", optional = true })
    add("Appearance", "style.fg", { type = "color", label = "Text color", optional = true })
    add("Appearance", "opacity", { type = "range", min = 0, max = 1, step = 0.05, default = 1, optional = true })

    add("Behavior", "enabled", { type = "bool", text = "Enabled", default = true, optional = true })
    add("Behavior", "visible", { type = "bool", text = "Visible", default = true, optional = true })
    add("Behavior", "tooltip", { type = "string", optional = true })

    if env.actions then
        schema[#schema + 1] = { type = "buttons", category = "Actions", buttons = env.actions }
    end
    return schema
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

    local statusBar
    local function say(msg)
        if statusBar then statusBar:setText(msg) end
    end

    -- Forward declarations
    local rebuildPreview, rebuildTree, rebuildInspector, selectNode, inspector, showCodeExport

    -- -------------------------------------------------------------------------
    -- Top Toolbar
    -- -------------------------------------------------------------------------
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

    local presetNames = {}
    for _, p in ipairs(UIBuilder.PRESETS) do presetNames[#presetNames + 1] = p.name end
    local presetDD = GUI.Dropdown.new({ options = presetNames, selected = 1, layoutProps = { width = 120 } })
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

    local themeDD = GUI.Dropdown.new({ options = THEMES, selected = curTheme, layoutProps = { width = 110 } })
    themeDD:on("change", function(ev)
        gui:setTheme(ev.item)
        say("Applied theme: " .. ev.item)
    end)

    local function caption(text, style)
        return GUI.Label.new({ text = text, style = style or { fg = "@textDisabled" } })
    end

    local toolbar = GUI.Toolbar.new({ layoutProps = { height = 40 }, items = {
        { widget = caption("UI Builder", { fg = "@heading" }) },
        { separator = true },
        { id = "edit", text = "Edit Mode", toggle = true, group = "mode", checked = true, shortcut = "Ctrl+P",
            tooltip = "Click widgets to inspect and configure them" },
        { id = "preview", text = "Interactive", toggle = true, group = "mode", shortcut = "Ctrl+P",
            tooltip = "Test clicks, sliders and typing live" },
        { separator = true },
        { id = "undo", text = "Undo", shortcut = "Ctrl+Z" },
        { id = "redo", text = "Redo", shortcut = "Ctrl+Y" },
        { separator = true },
        { widget = caption("Template:") },
        { widget = presetDD },
        { spacer = true },
        { id = "code", text = "Code / Export", shortcut = "Ctrl+E" },
        { widget = caption("Theme:") },
        { widget = themeDD },
    } })
    toolbar:on("change", function(ev)
        mode = ev.id
        rebuildPreview()
        say(mode == "edit" and "Edit mode enabled - click widgets to inspect and configure."
            or "Interactive preview active - test clicks, sliders and typing live!")
    end)
    toolbar:on("action", function(ev)
        if ev.id == "undo" then doUndo()
        elseif ev.id == "redo" then doRedo()
        elseif ev.id == "code" then showCodeExport() end
    end)
    app:add(toolbar)

    -- -------------------------------------------------------------------------
    -- Main Body: Palette (Left) | Canvas (Center) | Inspector (Right)
    -- -------------------------------------------------------------------------
    local body = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    body:setLayout("flex", { direction = "row", gap = 0 })
    app:add(body)

    -- LEFT: PALETTE
    local palettePanel = GUI.Container.new({ layoutProps = { width = 210 } })
    palettePanel:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
    palettePanel:add(GUI.Label.new({ text = "WIDGET PALETTE", layoutProps = { height = "auto" }, style = { fg = "@heading" } }))
    local searchInput = palettePanel:add(GUI.TextInput.new({ placeholder = "Filter widgets...", layoutProps = { height = 26 } }))
    palettePanel:add(GUI.Separator.new())

    local paletteScroll = palettePanel:add(GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 } }))
    paletteScroll:setLayout("flex", { direction = "column", gap = 10 })

    local catSections = {}
    for _, cat in ipairs(UIBuilder.PALETTE) do
        local catCol = paletteScroll:add(GUI.Container.new({ transparent = true, layoutProps = { height = "auto" } }))
        catCol:setLayout("flex", { direction = "column", gap = 4 })
        local catHeader = catCol:add(GUI.Label.new({ text = cat.category:upper(), layoutProps = { height = "auto" }, style = { fg = "@accent" } }))
        local itemEntries = {}
        for _, item in ipairs(cat.items) do
            local btn = catCol:add(GUI.Button.new({
                text = "+ " .. item.label,
                align = "left",
                layoutProps = { height = 24 },
                tooltip = item.tooltip or item.label,
            }))
            btn:setDraggable(true, { data = item.spec, type = "palette_widget", label = item.label })
            btn:on("action", function()
                pushUndo()
                local _, newId = UIBuilder.addNode(doc, selectedId, item.spec)
                selectedId = newId
                rebuildPreview()
                rebuildTree()
                rebuildInspector()
                say("Added " .. item.label)
            end)
            itemEntries[#itemEntries + 1] = { btn = btn, label = item.label:lower(), type = (item.type or ""):lower() }
        end
        catSections[#catSections + 1] = { col = catCol, header = catHeader, baseName = cat.category, items = itemEntries }
    end

    local function applyPaletteFilter(filterText)
        local query = (filterText or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        for _, section in ipairs(catSections) do
            local visibleCount = 0
            for _, entry in ipairs(section.items) do
                local matches = query == "" or entry.label:find(query, 1, true) or entry.type:find(query, 1, true)
                entry.btn.visible = matches
                if matches then visibleCount = visibleCount + 1 end
            end
            if visibleCount > 0 then
                section.col.visible = true
                if query == "" then
                    section.header:setText(section.baseName:upper())
                else
                    section.header:setText(string.format("%s (%d)", section.baseName:upper(), visibleCount))
                end
            else
                section.col.visible = false
            end
        end
    end

    searchInput:on("change", function(ev)
        applyPaletteFilter(ev.text)
    end)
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
    canvasWorkspace:setDropTarget("palette_widget")
    canvasWorkspace:on("drop", function(ev)
        if ev.data then
            pushUndo()
            local hit = hitTestNode(previewRoot, ev.x, ev.y)
            local curr = hit
            while curr and not curr.id and curr ~= previewRoot do
                curr = curr.parent
            end
            local targetId = (curr and curr.id) or selectedId or doc.id
            local _, newId = UIBuilder.addNode(doc, targetId, ev.data)
            selectedId = newId
            rebuildPreview()
            rebuildTree()
            rebuildInspector()
            say("Dropped " .. (ev.label or "widget") .. " into #" .. tostring(targetId))
        end
    end)

    -- Container holding the live preview
    local previewHolder = GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } })
    previewHolder:setLayout("flex", { direction = "column", gap = 0 })
    canvasWorkspace:add(previewHolder)

    -- Overlay that draws selection bounding box and intercepts clicks/drags in Edit Mode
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
        local node, parentNode = UIBuilder.findNode(doc, selectedId)
        local tag
        if node and node.x and node.y and parentNode and getContainerLayoutType(parentNode) == "absolute" then
            tag = string.format("%s#%s (%d×%d at %d,%d)", node.type or "Element", selectedId, gw, gh, node.x, node.y)
        else
            tag = string.format("%s#%s (%d×%d)", node and node.type or "Element", selectedId, gw, gh)
        end
        local font = r:getFont(11)
        local tw = font:getWidth(tag) + 12
        local th = 20
        local ty = gy - th - 4
        if ty < y then ty = gy + 4 end
        r:rect(gx, ty, tw, th, { 0.1, 0.35, 0.75, 0.95 }, 3)
        r:printIn(tag, gx + 6, ty + 2, tw - 12, th - 4, "center", { 1, 1, 1, 1 }, font)
    end

    -- The inspector shows the rendered size: refresh it when layout changes it.
    function SelectionOverlay:updateSelf()
        local target = selectedId and refs[selectedId]
        if mode ~= "edit" or not target or target:isDestroyed() then return end
        if target.w ~= self._tw or target.h ~= self._th then
            self._tw, self._th = target.w, target.h
            inspector:refresh()
        end
    end

    function SelectionOverlay:handleEvent(ev)
        if mode ~= "edit" then return end
        if ev.type == "mousedown" and ev.button == 1 then
            if selectedId and refs and refs[selectedId] and not refs[selectedId]:isDestroyed() then
                local target = refs[selectedId]
                local gx, gy = target:getGlobalPosition()
                local gw, gh = target.w, target.h
                local hx, hy = gx + gw, gy + gh
                if math.abs(ev.x - hx) <= 8 and math.abs(ev.y - hy) <= 8 then
                    self._dragging = "resize"
                    self._dragStartX = ev.x
                    self._dragStartY = ev.y
                    self._nodeStartW = target.w
                    self._nodeStartH = target.h
                    self._dragNode = UIBuilder.findNode(doc, selectedId)
                    pushUndo()
                    ev:stopPropagation()
                    return
                end
            end

            local hit = hitTestNode(previewRoot, ev.x, ev.y)
            local curr = hit
            while curr and not curr.id and curr ~= previewRoot do
                curr = curr.parent
            end
            local clickedId = (curr and curr.id) or doc.id
            if clickedId ~= selectedId then
                selectNode(clickedId)
            end

            local node, parentNode = UIBuilder.findNode(doc, selectedId)
            if node and parentNode and getContainerLayoutType(parentNode) == "absolute" and selectedId ~= doc.id then
                self._dragging = "move"
                self._dragStartX = ev.x
                self._dragStartY = ev.y
                self._nodeStartX = node.x or 0
                self._nodeStartY = node.y or 0
                self._dragNode = node
                pushUndo()
                ev:stopPropagation()
                return
            end
            ev:stopPropagation()
        elseif ev.type == "mousemove" and self._dragging and self._dragNode then
            if self._dragging == "resize" then
                local dx = ev.x - self._dragStartX
                local dy = ev.y - self._dragStartY
                self._dragNode.w = math.max(20, math.floor(self._nodeStartW + dx))
                self._dragNode.h = math.max(16, math.floor(self._nodeStartH + dy))
                rebuildPreview()
                inspector:refresh()
                ev:stopPropagation()
            elseif self._dragging == "move" then
                local dx = ev.x - self._dragStartX
                local dy = ev.y - self._dragStartY
                self._dragNode.x = math.max(0, math.floor(self._nodeStartX + dx))
                self._dragNode.y = math.max(0, math.floor(self._nodeStartY + dy))
                rebuildPreview()
                inspector:refresh()
                ev:stopPropagation()
            end
        elseif ev.type == "mouseup" and ev.button == 1 and self._dragging then
            self._dragging = nil
            self._dragNode = nil
            rebuildPreview()
            rebuildTree()
            rebuildInspector()
            say("Updated geometry")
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
    local rightPanel = GUI.Container.new({ layoutProps = { width = 330 } })
    rightPanel:setLayout("flex", { direction = "column", gap = 0 })

    local rightTabs = rightPanel:add(GUI.Tabs.new({
        tabs = {
            { title = "Properties" },
            { title = "Hierarchy" },
        },
        layoutProps = { grow = 1 }
    }))

    -- Tab 1: Properties (GUI.Inspector over the selected spec node)
    local propTab = assert(rightTabs:getContent(1))
    propTab:setLayout("flex", { direction = "column", gap = 0 })
    inspector = propTab:add(GUI.Inspector.new({
        layoutProps = { grow = 1 },
        emptyText = "No element selected.\nClick a component on the canvas or tree to edit its properties.",
    }))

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
    statusBar = GUI.StatusBar.new({ layoutProps = { height = 26 }, segments = {
        { id = "message", text = "Ready · Edit Mode" },
        { id = "count", text = "0 elements", width = 120, align = "right" },
    } })
    app:add(statusBar)

    -- -------------------------------------------------------------------------
    -- View & Model Synchronization
    -- -------------------------------------------------------------------------

    local function countElements(node)
        local count = 1
        if node.children then
            for _, ch in ipairs(node.children) do count = count + countElements(ch) end
        end
        if node.tabs then
            for _, tab in ipairs(node.tabs) do
                if type(tab) == "table" and tab.children then
                    for _, ch in ipairs(tab.children) do count = count + countElements(ch) end
                end
            end
        end
        if node.sections then
            for _, sec in ipairs(node.sections) do
                if type(sec) == "table" and sec.children then
                    for _, ch in ipairs(sec.children) do count = count + countElements(ch) end
                end
            end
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
        if node.tabs and #node.tabs > 0 then
            treeNode.children = treeNode.children or {}
            for i, tab in ipairs(node.tabs) do
                if type(tab) == "table" then
                    local tabTitle = tab.title or ("Tab " .. i)
                    local tabNode = { text = "Tab: " .. tabTitle, nodeId = tab.id or (node.id .. "_tab_" .. i), expanded = true, children = {} }
                    if tab.children then
                        for _, tch in ipairs(tab.children) do
                            tabNode.children[#tabNode.children + 1] = buildTreeNodes(tch)
                        end
                    end
                    treeNode.children[#treeNode.children + 1] = tabNode
                end
            end
        end
        if node.sections and #node.sections > 0 then
            treeNode.children = treeNode.children or {}
            for i, sec in ipairs(node.sections) do
                if type(sec) == "table" then
                    local secTitle = sec.title or ("Section " .. i)
                    local secNode = { text = "Sec: " .. secTitle, nodeId = sec.id or (node.id .. "_sec_" .. i), expanded = true, children = {} }
                    if sec.children then
                        for _, sch in ipairs(sec.children) do
                            secNode.children[#secNode.children + 1] = buildTreeNodes(sch)
                        end
                    end
                    treeNode.children[#treeNode.children + 1] = secNode
                end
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
        statusBar:setSegment("count", string.format("%d elements", countElements(doc)))
    end

    rebuildPreview = function()
        clearElement(previewHolder)
        selOverlay._tw = nil -- the new elements have no size yet: the overlay refreshes the inspector once they do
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
        local node, pNode = UIBuilder.findNode(doc, id)
        if node then
            local pLayout = pNode and getContainerLayoutType(pNode)
            local info = string.format("Selected: %s#%s", node.type or "Element", node.id or "")
            if pLayout then
                info = info .. string.format(" [Parent: %s (%s)]", pNode.type or "Container", pLayout)
            end
            say(info)
        end
    end

    -- Buttons of the "Actions" category; every one works on the selected node.
    local function selectedIsRoot() return selectedId == doc.id end
    local function editSelected(msg, fn)
        local parent = select(2, UIBuilder.findNode(doc, selectedId))
        pushUndo()
        selectedId = fn(parent) or selectedId
        rebuildPreview()
        rebuildTree()
        rebuildInspector()
        say(msg)
    end
    local schemaEnv = {
        getDoc = function() return doc end,
        getElement = function(id) return refs[id] end,
        getParent = function(id)
            local _, p = UIBuilder.findNode(doc, id)
            return p
        end,
        actions = {
            { text = "Duplicate", tooltip = "Copy the element next to itself.", action = function()
                editSelected("Duplicated " .. selectedId, function()
                    local clone = UIBuilder.duplicateNode(doc, selectedId)
                    return clone and clone.id
                end)
            end },
            { text = "Delete", tooltip = "Remove the element and its children.", enabled = function() return not selectedIsRoot() end,
                action = function()
                    editSelected("Deleted " .. selectedId, function(parent)
                        UIBuilder.removeNode(doc, selectedId)
                        return parent and parent.id
                    end)
                end },
            { text = "Up", tooltip = "Move before the previous sibling.", enabled = function() return not selectedIsRoot() end,
                action = function() editSelected("Moved up", function() UIBuilder.moveNode(doc, selectedId, -1) end) end },
            { text = "Down", tooltip = "Move after the next sibling.", enabled = function() return not selectedIsRoot() end,
                action = function() editSelected("Moved down", function() UIBuilder.moveNode(doc, selectedId, 1) end) end },
        },
    }
    local schemaCache = {}
    local function schemaOf(typeName)
        typeName = typeName or "Element"
        schemaCache[typeName] = schemaCache[typeName] or UIBuilder.schemaFor(typeName, schemaEnv)
        return schemaCache[typeName]
    end

    -- One undo step per edit gesture (a drag, a typing session, a click), taken before the first write.
    inspector:on("beginedit", function() pushUndo() end)
    inspector:on("change", function(ev)
        local node = ev.object
        if node then
            if ev.key == "id" then
                selectedId = ev.value
                inspector:setHeader(node.type or "Element", "#" .. tostring(node.id))
                rebuildTree()
            elseif ev.key == "text" and refs[node.id] and refs[node.id].setText and node.type ~= "RichText" and node.type ~= "Markdown" and node.type ~= "CodeEditor" then
                refs[node.id]:setText(node.text or "", false) -- keeps the preview (and the typing) smooth
                rebuildTree()
                return
            end
        end
        rebuildPreview()
        inspector:refresh() -- an edit can move others (a Slider's orientation changes its size)
    end)
    inspector:on("invalid", function(ev) say(ev.message or "Invalid value.") end)

    rebuildInspector = function()
        local node = selectedId and UIBuilder.findNode(doc, selectedId) or nil
        if not node then
            inspector:setHeader(nil)
            inspector:setTarget(nil)
            return
        end
        inspector:setHeader(node.type or "Element", "#" .. tostring(node.id))
        inspector:setTarget(node, schemaOf(node.type))
        inspector:refresh()
    end

    -- -------------------------------------------------------------------------
    -- Export & Code Preview Window
    -- -------------------------------------------------------------------------

    function showCodeExport()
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

    -- Keyboard Shortcuts
    gui.keyboard:bind("ctrl+z", doUndo)
    gui.keyboard:bind("ctrl+y", doRedo)
    gui.keyboard:bind("ctrl+e", showCodeExport)
    gui.keyboard:bind("ctrl+p", function()
        toolbar:setChecked(mode == "edit" and "preview" or "edit", true) -- its "change" switches the mode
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
        inspector = inspector,
        getRefs = function() return refs end,
        undo = doUndo,
        redo = doRedo,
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
