-- Declarative UI DSL and layout loader (Lua tables and JSON / JSONC).
--
-- Allows declaring widget trees, windows, layouts, styles, data bindings, keyboard
-- shortcuts, and event handlers as pure data (Lua tables or JSON files), separating
-- screen structure from game logic.
local prefix = (...):match("^(.*)%.[^.]+$")
local base = prefix:gsub("%.core$", "")
local Element = require(prefix .. ".element")
local JSON = require(prefix .. ".json")
local loadChunk = loadstring or load

---@class GUI.BuildOptions
---@field context? GUI.Context                     # target GUI context (for windows, shortcuts, root attachment)
---@field parent? GUI.Element                      # parent element to attach built node(s) to
---@field attach? boolean                          # false = do not auto-attach to context.root / parent (default true)
---@field handlers? table<string, fun(...)>        # named event/action callbacks
---@field actions? table<string, fun(...)>         # alias for `handlers`
---@field controller? table                        # object whose methods are called as `controller:fn(ev, el, refs)`
---@field state? table                             # state table for two-way `bind` properties
---@field data? table                              # alias for `state`
---@field components? table<string, function|table># local custom components/templates
---@field refs? table<string, GUI.Element>         # table populated with `[id] = element`
---@field baseDir? string                          # base directory for resolving relative `Include` paths
---@field env? table                               # optional environment table passed to loaded `.lua` layout files
---@field [string] any

---@class GUI.BindSpec
---@field key string
---@field prop? string
---@field event? string
---@field format? fun(v: any): any
---@field parse? fun(v: any): any

---@class GUI.NodeSpec
---@field type? string|table|fun(props: table, build: fun(spec: table): GUI.Element): GUI.Element
---@field widget? string|table
---@field id? string
---@field name? string
---@field class? string|string[]
---@field layout? string|table
---@field children? (GUI.NodeSpec|GUI.Element)[]
---@field on? table<string, string|fun(ev: GUI.Event, el: GUI.Element, refs: table)>
---@field events? table<string, string|fun(ev: GUI.Event, el: GUI.Element, refs: table)>
---@field bind? string|GUI.BindSpec
---@field tooltip? string|{ text: string, delay?: number }
---@field shortcuts? table<string, string|function>|{ key: string, action: string|function, repeatable?: boolean }[]
---@field [string] any

---@class GUI.DSL
local DSL = {
    components = {},
}

---------------------------------------------------------------------------
-- Widget & Shorthand Registry
---------------------------------------------------------------------------

local WIDGET_PATHS = {
    element      = ".core.element",
    widget       = ".widgets.widget",
    container    = ".widgets.container",
    label        = ".widgets.label",
    badge        = ".widgets.badge",
    separator    = ".widgets.separator",
    button       = ".widgets.button",
    imagebutton  = ".widgets.image_button",
    checkbox     = ".widgets.checkbox",
    radio        = ".widgets.radio",
    toggle       = ".widgets.toggle",
    image        = ".widgets.image",
    imageviewer  = ".widgets.image_viewer",
    progressbar  = ".widgets.progress_bar",
    slider       = ".widgets.slider",
    dial         = ".widgets.dial",
    stepper      = ".widgets.stepper",
    breadcrumb   = ".widgets.breadcrumb",
    inspector    = ".widgets.inspector",
    colorpicker  = ".widgets.color_picker",
    toolbar      = ".widgets.toolbar",
    statusbar    = ".widgets.status_bar",
    tooltip      = ".widgets.tooltip",
    toast        = ".widgets.toast",
    textinput    = ".widgets.text_input",
    spinbox      = ".widgets.spinbox",
    textarea     = ".widgets.text_area",
    codeeditor   = ".widgets.code_editor",
    scrollbar    = ".widgets.scrollbar",
    rowview      = ".widgets.rows",
    list         = ".widgets.list",
    listview     = ".widgets.list_view",
    tree         = ".widgets.tree",
    table        = ".widgets.table",
    menu         = ".widgets.menu",
    dropdown     = ".widgets.dropdown",
    combobox     = ".widgets.combobox",
    menubar      = ".widgets.menubar",
    filedialog   = ".widgets.file_dialog",
    tabs         = ".widgets.tabs",
    carousel     = ".widgets.carousel",
    grapheditor  = ".widgets.graph_editor",
    accordion    = ".widgets.accordion",
    logview      = ".widgets.log_view",
    markdown     = ".widgets.markdown",
    richtext     = ".widgets.rich_text",
    console      = ".widgets.console",
    canvas       = ".widgets.canvas",
    radialmenu   = ".widgets.radial_menu",
    touchcontrols = ".widgets.touch_controls",
    joystick     = ".widgets.joystick",
    touchbutton  = ".widgets.touch_button",
    buttoncluster = ".widgets.button_cluster",
    touchpad     = ".widgets.touch_pad",
    touchslider  = ".widgets.touch_slider",
    radialbutton = ".widgets.radial_button",
    dpad         = ".widgets.dpad",
    aimbutton    = ".widgets.aim_button",
    steeringwheel = ".widgets.steering_wheel",
    window       = ".window.window",
    windowmanager = ".window.manager",
}

local CANONICAL_NAMES = {
    element      = "Element",
    widget       = "Widget",
    container    = "Container",
    label        = "Label",
    badge        = "Badge",
    separator    = "Separator",
    button       = "Button",
    imagebutton  = "ImageButton",
    checkbox     = "Checkbox",
    radio        = "Radio",
    toggle       = "Toggle",
    image        = "Image",
    imageviewer  = "ImageViewer",
    progressbar  = "ProgressBar",
    slider       = "Slider",
    dial         = "Dial",
    stepper      = "Stepper",
    breadcrumb   = "Breadcrumb",
    inspector    = "Inspector",
    colorpicker  = "ColorPicker",
    toolbar      = "Toolbar",
    statusbar    = "StatusBar",
    tooltip      = "Tooltip",
    toast        = "Toast",
    textinput    = "TextInput",
    spinbox      = "SpinBox",
    textarea     = "TextArea",
    codeeditor   = "CodeEditor",
    scrollbar    = "Scrollbar",
    rowview      = "RowView",
    list         = "List",
    listview     = "ListView",
    tree         = "Tree",
    table        = "Table",
    menu         = "Menu",
    dropdown     = "Dropdown",
    combobox     = "ComboBox",
    menubar      = "MenuBar",
    filedialog   = "FileDialog",
    tabs         = "Tabs",
    carousel     = "Carousel",
    grapheditor  = "GraphEditor",
    accordion    = "Accordion",
    logview      = "LogView",
    markdown     = "Markdown",
    richtext     = "RichText",
    console      = "Console",
    canvas       = "Canvas",
    radialmenu   = "RadialMenu",
    touchcontrols = "TouchControls",
    joystick     = "Joystick",
    touchbutton  = "TouchButton",
    buttoncluster = "ButtonCluster",
    touchpad     = "TouchPad",
    touchslider  = "TouchSlider",
    radialbutton = "RadialButton",
    dpad         = "DPad",
    aimbutton    = "AimButton",
    steeringwheel = "SteeringWheel",
    window      = "Window",
    windowmanager = "WindowManager",
}

-- Structural/layout widget aliases
local SHORTHAND_TYPES = {
    vbox       = { widget = "container", transparent = true, layout = { type = "flex", direction = "column" }, canonical = "Container" },
    column     = { widget = "container", transparent = true, layout = { type = "flex", direction = "column" }, canonical = "Container" },
    hbox       = { widget = "container", transparent = true, layout = { type = "flex", direction = "row" }, canonical = "Container" },
    row        = { widget = "container", transparent = true, layout = { type = "flex", direction = "row" }, canonical = "Container" },
    grid       = { widget = "container", transparent = true, layout = { type = "grid" }, canonical = "Container" },
    panel      = { widget = "container", transparent = false, canonical = "Container" },
    box        = { widget = "container", transparent = false, canonical = "Container" },
    scrollbox  = { widget = "container", overflow = "auto", canonical = "Container" },
    scrollview = { widget = "container", overflow = "auto", canonical = "Container" },
    spacer     = { widget = "element", hittable = false, grow = 1, canonical = "Element" },
}

local function normalizeTypeName(name)
    if type(name) ~= "string" then return "" end
    return (name:lower():gsub("[_%-%s]", ""))
end

local classCache = {}

local function getWidgetClass(normName)
    local cls = classCache[normName]
    if not cls then
        local rel = WIDGET_PATHS[normName]
        if rel then
            cls = require(base .. rel)
            classCache[normName] = cls
        end
    end
    return cls
end

---Registers a custom reusable component (constructor function or template table).
---@param name string
---@param component fun(props: table, build: fun(spec: table): GUI.Element): (GUI.Element|table) | table
function DSL.registerComponent(name, component)
    assert(type(name) == "string" and name ~= "", "registerComponent: name must be a non-empty string")
    assert(type(component) == "function" or type(component) == "table", "registerComponent: component must be a function or table")
    DSL.components[name] = component
    DSL.components[normalizeTypeName(name)] = component
end

---Removes a registered custom component.
---@param name string
function DSL.unregisterComponent(name)
    DSL.components[name] = nil
    DSL.components[normalizeTypeName(name)] = nil
end

---------------------------------------------------------------------------
-- Helpers: Deep Copy, State Paths, Handler Resolution
---------------------------------------------------------------------------

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    if t.children and type(t.add) == "function" then return t end -- do not clone live Elements
    local copy = {}
    for k, v in pairs(t) do
        copy[k] = deepCopy(v)
    end
    return copy
end

local function getStatePath(state, path)
    if not state or not path then return nil end
    if state[path] ~= nil then return state[path] end
    local cur = state
    for part in tostring(path):gmatch("[^.]+") do
        if type(cur) ~= "table" then return nil end
        cur = cur[part]
    end
    return cur
end

local function setStatePath(state, path, val)
    if not state or not path then return end
    if not tostring(path):find(".", 1, true) then
        state[path] = val
        return
    end
    local parts = {}
    for part in tostring(path):gmatch("[^.]+") do
        parts[#parts + 1] = part
    end
    local cur = state
    for i = 1, #parts - 1 do
        local k = parts[i]
        if type(cur[k]) ~= "table" then cur[k] = {} end
        cur = cur[k]
    end
    cur[parts[#parts]] = val
end

local RESERVED_OPTS = {
    context = true, parent = true, attach = true, handlers = true, actions = true,
    controller = true, state = true, data = true, components = true, refs = true,
    baseDir = true, env = true,
}

local function resolveHandler(specFn, opts, refs)
    if type(specFn) == "function" then
        return function(ev, el)
            return specFn(ev, el, refs)
        end
    end
    if type(specFn) ~= "string" then return nil end
    local name = specFn
    local altName
    if name:sub(1, 2) == "on" and #name > 2 and name:sub(3, 3):match("%u") then
        altName = name:sub(3, 3):lower() .. name:sub(4)
    else
        altName = "on" .. name:sub(1, 1):upper() .. name:sub(2)
    end

    return function(ev, el)
        if not opts then return end
        local h = opts.handlers or opts.actions
        local fn = h and (h[name] or h[altName])
        if type(fn) == "function" then
            return fn(ev, el, refs)
        end
        local ctrl = opts.controller
        if type(ctrl) == "table" then
            local m = ctrl[name] or ctrl[altName]
            if type(m) == "function" then
                return m(ctrl, ev, el, refs)
            end
        end
        if not RESERVED_OPTS[name] and type(opts[name]) == "function" then
            return opts[name](ev, el, refs)
        end
        if altName and not RESERVED_OPTS[altName] and type(opts[altName]) == "function" then
            return opts[altName](ev, el, refs)
        end
    end
end

-- Resolves string `action` names inside Menu / MenuBar / contextMenu item trees.
local function resolveMenuItems(items, opts, refs, ownerEl)
    if type(items) ~= "table" then return items end
    local out = {}
    for i, item in ipairs(items) do
        if type(item) == "table" then
            local copy = {}
            for k, v in pairs(item) do copy[k] = v end
            if type(copy.action) == "string" or type(copy.action) == "function" then
                local orig = copy.action
                local resolved = resolveHandler(orig, opts, refs)
                if resolved then
                    copy.action = function(it)
                        return resolved({ type = "select", item = it, target = ownerEl }, ownerEl)
                    end
                end
            end
            if type(copy.items) == "table" then
                copy.items = resolveMenuItems(copy.items, opts, refs, ownerEl)
            end
            out[i] = copy
        else
            out[i] = item
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Layout Normalization
---------------------------------------------------------------------------

local LAYOUT_SHORTHANDS = {
    vbox     = { engine = "flex", opts = { direction = "column" } },
    column   = { engine = "flex", opts = { direction = "column" } },
    col      = { engine = "flex", opts = { direction = "column" } },
    hbox     = { engine = "flex", opts = { direction = "row" } },
    row      = { engine = "flex", opts = { direction = "row" } },
    flex     = { engine = "flex", opts = {} },
    grid     = { engine = "grid", opts = {} },
    anchors  = { engine = "anchors", opts = {} },
    absolute = { engine = "absolute", opts = {} },
}

local FLEX_CONTAINER_KEYS = {
    "direction", "gap", "padding", "justify", "align", "wrap", "crossGap", "alignContent",
}

local GRID_CONTAINER_KEYS = {
    "columns", "rows", "gap", "colGap", "rowGap", "padding",
}

local function applyDeclarativeLayout(el, layoutSpec, rawSpec, isContainerLike)
    if not layoutSpec then return end
    if type(layoutSpec) == "table" and layoutSpec.apply and layoutSpec.measure then
        el:setLayout(layoutSpec)
        return
    end
    local engineName, engineOpts
    if type(layoutSpec) == "string" then
        local norm = layoutSpec:lower()
        local sh = LAYOUT_SHORTHANDS[norm]
        if sh then
            engineName = sh.engine
            engineOpts = deepCopy(sh.opts)
        else
            engineName = norm
            engineOpts = {}
        end
    elseif type(layoutSpec) == "table" then
        local rawType = layoutSpec.type or layoutSpec.engine or layoutSpec[1]
        if type(rawType) == "string" then
            local sh = LAYOUT_SHORTHANDS[rawType:lower()]
            if sh then
                engineName = sh.engine
                engineOpts = deepCopy(sh.opts)
            else
                engineName = rawType:lower()
                engineOpts = {}
            end
        else
            engineOpts = {}
            if layoutSpec.columns or layoutSpec.rows then
                engineName = "grid"
            else
                engineName = "flex"
            end
        end
        for k, v in pairs(layoutSpec) do
            if k ~= "type" and k ~= "engine" and k ~= 1 then
                engineOpts[k] = deepCopy(v)
            end
        end
    end

    if not engineName then return end

    -- Pull container-level layout shorthands from `rawSpec` if not already in `engineOpts`
    if rawSpec and isContainerLike then
        local keys = engineName == "grid" and GRID_CONTAINER_KEYS or (engineName == "flex" and FLEX_CONTAINER_KEYS or nil)
        if keys then
            for _, k in ipairs(keys) do
                if engineOpts[k] == nil and rawSpec[k] ~= nil then
                    -- Do not copy `padding` into engineOpts if the Element box-model already has `el.padding`
                    if k ~= "padding" or el.padding == nil then
                        engineOpts[k] = deepCopy(rawSpec[k])
                    end
                end
            end
        end
    end

    el:setLayout(engineName, engineOpts)
end

---------------------------------------------------------------------------
-- Value Getter / Setter & Two-Way Binding
---------------------------------------------------------------------------

---Gets the current interactive value of a single element.
---@param el GUI.Element
---@return any
function DSL.getElementValue(el)
    if not el or el._destroyed then return nil end
    if el.isRadio then
        return el.checked == true
    elseif el.setChecked ~= nil then
        return el.checked == true
    elseif el.options ~= nil and el.setSelected ~= nil then -- Dropdown
        local v = el:getValue()
        if v == nil then return el.selected end
        return v
    elseif el.options ~= nil and el.setText ~= nil then -- ComboBox
        return el:getValue()
    elseif el.getText ~= nil and el.setText ~= nil then -- TextInput, TextArea, CodeEditor
        return el:getText()
    elseif el.setValue ~= nil and el.value ~= nil then -- Slider, SpinBox, ProgressBar, Scrollbar
        return el.getValue and el:getValue() or el.value
    elseif el.tabs ~= nil and el.getSelected ~= nil then -- Tabs
        return el:getSelected()
    elseif el.slides ~= nil and el.getIndex ~= nil then -- Carousel
        return el:getIndex()
    elseif el.getSelectedIndex ~= nil then -- List, Tree, Table
        return el.multiple and el:getSelectedIndices() or el:getSelectedIndex()
    elseif el.text ~= nil then -- Label, Button, Markdown
        return el.text
    end
    return nil
end

---Sets the interactive value of a single element.
---@param el GUI.Element
---@param val any
---@param silent? boolean  # default true
---@return boolean changed
function DSL.setElementValue(el, val, silent)
    if not el or el._destroyed then return false end
    if silent == nil then silent = true end
    if el.isRadio then
        if type(val) == "boolean" then
            return el:setChecked(val, silent)
        else
            local radioVal = el.value
            if radioVal == nil then radioVal = el.id or el.text end
            return el:setChecked(val == radioVal, silent)
        end
    elseif el.setChecked ~= nil then
        return el:setChecked(not not val, silent)
    elseif el.options ~= nil and el.setSelected ~= nil then -- Dropdown
        if type(val) == "number" and el.options[val] then
            return el:setSelected(val, silent)
        end
        for i, opt in ipairs(el.options) do
            local ov = opt
            if type(opt) == "table" then
                ov = opt.value
                if ov == nil then ov = opt.text end
            end
            local ot = type(opt) == "table" and opt.text or tostring(opt)
            if ov == val or ot == val then
                return el:setSelected(i, silent)
            end
        end
        return false
    elseif el.options ~= nil and el.setText ~= nil then -- ComboBox
        el:setText(val == nil and "" or tostring(val), silent)
        return true
    elseif el.getText ~= nil and el.setText ~= nil then -- TextInput, TextArea, CodeEditor
        el:setText(val == nil and "" or tostring(val), silent)
        return true
    elseif el.setValue ~= nil then -- Slider, SpinBox, ProgressBar, Scrollbar
        local n = tonumber(val)
        if n then
            el:setValue(n, silent)
            return true
        end
        return false
    elseif el.tabs ~= nil and el.select ~= nil then -- Tabs
        if type(val) == "number" then return el:select(val) or false end
    elseif el.slides ~= nil and el.select ~= nil then -- Carousel
        if type(val) == "number" then return el:select(val, not silent) or false end
    elseif el.getSelectedIndex ~= nil and el.select ~= nil then -- List, Tree, Table
        if type(val) == "table" then
            el:clearSelection()
            for _, idx in ipairs(val) do el:select(idx, "toggle") end
            return true
        elseif type(val) == "number" then
            return el:select(val)
        end
    elseif el.setText ~= nil then -- Label, Button, Markdown
        el:setText(val == nil and "" or tostring(val))
        return true
    end
    return false
end

local function setupBinding(el, bindSpec, state)
    local key, prop, eventName, formatFn, parseFn
    if type(bindSpec) == "string" then
        key = bindSpec
    elseif type(bindSpec) == "table" then
        key = bindSpec.key or bindSpec[1]
        prop = bindSpec.prop
        eventName = bindSpec.event
        formatFn = bindSpec.format
        parseFn = bindSpec.parse
    end
    if not key then return end
    el.bind = key

    if state then
        local initVal = getStatePath(state, key)
        if initVal ~= nil then
            local v = formatFn and formatFn(initVal) or initVal
            if prop then
                local setter = "set" .. prop:sub(1, 1):upper() .. prop:sub(2)
                if type(el[setter]) == "function" then
                    el[setter](el, v, true)
                else
                    el[prop] = v
                end
            else
                DSL.setElementValue(el, v, true)
            end
        end
    end

    local evType = eventName or "change"
    el:on(evType, function(ev)
        if not state then return end
        local newVal
        if el.isRadio then
            if not el.checked then return end
            newVal = el.value
            if newVal == nil then newVal = el.id or el.text or true end
        elseif ev and ev.value ~= nil then
            newVal = ev.value
        elseif ev and ev.text ~= nil then
            newVal = ev.text
        elseif ev and ev.index ~= nil then
            newVal = ev.index
        else
            newVal = DSL.getElementValue(el)
        end
        if parseFn then newVal = parseFn(newVal) end
        setStatePath(state, key, newVal)
    end)
end

---Collects the current values of all interactive or bound elements in `root`'s subtree.
---@param root GUI.Element
---@return table<string, any>
function DSL.getValues(root)
    local out = {}
    local function visit(el)
        if not el or el._destroyed then return end
        local key = el.bind or el.id or el.name
        if el.isRadio and el.group and el.checked then
            local groupVal = el.value
            if groupVal == nil then groupVal = el.id or el.text or true end
            out[el.group] = groupVal
        end
        if key and key ~= "root" and key ~= "windows" then
            -- Only include value-bearing widgets (or explicitly bound elements)
            local isValueWidget = el.setChecked ~= nil or el.setValue ~= nil or el.getText ~= nil
                or el.options ~= nil or el.getSelectedIndex ~= nil or el.tabs ~= nil
                or el.slides ~= nil or el.bind ~= nil
            if isValueWidget then
                out[key] = DSL.getElementValue(el)
            end
        end
        for _, child in ipairs(el.children) do
            visit(child)
        end
    end
    visit(root)
    return out
end

---Updates elements in `root`'s subtree matching keys (`bind`, `id`, `name`, or radio `group`).
---@param root GUI.Element
---@param values table<string, any>
---@param silent? boolean  # default true
function DSL.setValues(root, values, silent)
    if type(values) ~= "table" then return end
    local function visit(el)
        if not el or el._destroyed then return end
        if el.isRadio and el.group and values[el.group] ~= nil then
            DSL.setElementValue(el, values[el.group], silent)
        end
        local key = el.bind
        if key and getStatePath(values, key) ~= nil then
            DSL.setElementValue(el, getStatePath(values, key), silent)
        else
            local id = el.id or el.name
            if id and values[id] ~= nil then
                DSL.setElementValue(el, values[id], silent)
            end
        end
        for _, child in ipairs(el.children) do
            visit(child)
        end
    end
    visit(root)
end

---------------------------------------------------------------------------
-- Core Node Builder
---------------------------------------------------------------------------

local META_KEYS = {
    type = true, widget = true, kind = true,
    id = true, ref = true, class = true, classes = true,
    layout = true, children = true,
    on = true, events = true, bind = true,
    tooltip = true, shortcuts = true,
    grow = true, shrink = true, alignSelf = true,
    col = true, row = true, colSpan = true, rowSpan = true,
    halign = true, valign = true, anchors = true,
}

local LAYOUT_PROP_KEYS = {
    "grow", "shrink", "alignSelf",
    "col", "row", "colSpan", "rowSpan",
    "halign", "valign", "anchors",
    "minW", "maxW", "minH", "maxH",
}

local FLEX_ONLY_KEYS = {
    direction = true, justify = true, crossGap = true, alignContent = true,
}

local GRID_ONLY_KEYS = {
    colGap = true, rowGap = true,
}

local buildNode

local function buildContainerBlock(blockSpec, opts, refs, ctx)
    if blockSpec.content then
        return buildNode(blockSpec.content, opts, refs, ctx, nil)
    end
    local Container = getWidgetClass("container")
    local cProps = {
        transparent = blockSpec.transparent ~= false,
        padding = blockSpec.padding,
        borderWidth = blockSpec.borderWidth,
        style = blockSpec.style and deepCopy(blockSpec.style) or nil,
        overflow = blockSpec.overflow,
        overflowX = blockSpec.overflowX,
        overflowY = blockSpec.overflowY,
        w = type(blockSpec.w) == "number" and blockSpec.w or nil,
        h = type(blockSpec.h) == "number" and blockSpec.h or nil,
    }
    local cont = Container.new(cProps)
    if blockSpec.id then
        cont.id = blockSpec.id
        cont.name = cont.name or blockSpec.id
        refs[blockSpec.id] = cont
    end
    local layoutSpec = blockSpec.layout
    if not layoutSpec and (blockSpec.direction or blockSpec.gap or blockSpec.justify or blockSpec.align) then
        layoutSpec = "flex"
    elseif not layoutSpec and (blockSpec.columns or blockSpec.rows) then
        layoutSpec = "grid"
    elseif not layoutSpec and blockSpec.layout ~= false and blockSpec.layout ~= "none" then
        layoutSpec = "vbox"
    end
    if layoutSpec then
        applyDeclarativeLayout(cont, layoutSpec, blockSpec, true)
    end
    cont._autoW = (cProps.w == nil)
    cont._autoH = (cProps.h == nil)
    local kids = blockSpec.children
    if not kids then
        kids = {}
        local startIdx = (type(blockSpec[1]) == "string") and 2 or 1
        for i = startIdx, #blockSpec do
            if type(blockSpec[i]) == "table" then kids[#kids + 1] = blockSpec[i] end
        end
    end
    for _, childSpec in ipairs(kids) do
        local child = buildNode(childSpec, opts, refs, ctx, cont)
        if child and child.parent ~= cont then cont:add(child) end
    end
    return cont
end

buildNode = function(spec, opts, refs, ctx, parent)
    if type(spec) ~= "table" then
        error("DSL.build: expected a table specification, got " .. type(spec), 2)
    end
    -- Already an Element instance
    if spec.children and type(spec.add) == "function" then
        if spec.id then refs[spec.id] = spec end
        if parent and spec.parent ~= parent then parent:add(spec) end
        return spec
    end

    local rawType = spec.type or spec.widget or spec.kind
    local positionalType = false
    if not rawType and (type(spec[1]) == "string" or (type(spec[1]) == "table" and rawget(spec[1], "__index") == spec[1])) then
        rawType = spec[1]
        positionalType = true
    end

    -- Handle `Include`
    local normRaw = type(rawType) == "string" and normalizeTypeName(rawType) or nil
    if normRaw == "include" or (not rawType and (spec.include or spec.src)) then
        local incPath = spec.src or spec.path or spec.file or spec.include
        assert(type(incPath) == "string", "DSL Include: missing 'src' or 'path'")
        if opts and opts.baseDir and opts.baseDir ~= "" and not incPath:match("^[/\\]") then
            local candidate = opts.baseDir:gsub("[/\\]+$", "") .. "/" .. incPath
            if love and love.filesystem and love.filesystem.getInfo(candidate) then
                incPath = candidate
            end
        end
        local loadedSpec = DSL.readSpec(incPath, opts)
        local merged = deepCopy(loadedSpec)
        for k, v in pairs(spec) do
            if k ~= "type" and k ~= "widget" and k ~= "kind" and k ~= "src" and k ~= "path"
                and k ~= "file" and k ~= "include" and not (positionalType and k == 1) then
                if k == "style" and type(merged.style) == "table" and type(v) == "table" then
                    for sk, sv in pairs(v) do merged.style[sk] = deepCopy(sv) end
                elseif k == "layoutProps" and type(merged.layoutProps) == "table" and type(v) == "table" then
                    for lk, lv in pairs(v) do merged.layoutProps[lk] = deepCopy(lv) end
                else
                    merged[k] = deepCopy(v)
                end
            end
        end
        return buildNode(merged, opts, refs, ctx, parent)
    end

    -- Default type if omitted
    if not rawType then
        if spec.title ~= nil and (spec.closable ~= nil or spec.resizable ~= nil or spec.modal ~= nil or spec.dock ~= nil) then
            rawType = "Window"
        else
            rawType = "Container"
        end
    end

    -- Custom component resolution (from opts.components or DSL.components)
    if type(rawType) == "string" then
        local comp = (opts and opts.components and (opts.components[rawType] or opts.components[normRaw]))
            or DSL.components[rawType] or DSL.components[normRaw]
        if comp then
            if type(comp) == "function" then
                local copyProps = deepCopy(spec)
                if positionalType then table.remove(copyProps, 1) end
                local res = comp(copyProps, function(subSpec)
                    return buildNode(subSpec, opts, refs, ctx, nil)
                end)
                assert(type(res) == "table", "DSL custom component '" .. rawType .. "' must return a table or Element")
                local el = (res.children and type(res.add) == "function") and res or buildNode(res, opts, refs, ctx, parent)
                if spec.id then
                    el.id = spec.id
                    el.name = el.name or spec.id
                    refs[spec.id] = el
                end
                if parent and el.parent ~= parent then parent:add(el) end
                return el
            elseif type(comp) == "table" then
                local merged = deepCopy(comp)
                for k, v in pairs(spec) do
                    if k ~= "type" and k ~= "widget" and k ~= "kind" and not (positionalType and k == 1) then
                        merged[k] = deepCopy(v)
                    end
                end
                return buildNode(merged, opts, refs, ctx, parent)
            end
        end
    end

    -- Resolve widget class and shorthand defaults
    local widgetClass
    local shorthand
    local canonicalType = "Element"
    if type(rawType) == "table" then
        widgetClass = rawType
        canonicalType = rawType._dslType or "Custom"
    elseif type(rawType) == "function" then
        local copyProps = deepCopy(spec)
        local el = rawType(copyProps)
        if spec.id then
            el.id = spec.id
            el.name = el.name or spec.id
            refs[spec.id] = el
        end
        if parent and el.parent ~= parent then parent:add(el) end
        return el
    elseif type(rawType) == "string" then
        shorthand = SHORTHAND_TYPES[normRaw]
        local lookup = shorthand and shorthand.widget or normRaw
        widgetClass = getWidgetClass(lookup)
        if not widgetClass then
            error("DSL.build: unknown widget type '" .. tostring(rawType) .. "'", 2)
        end
        canonicalType = (shorthand and shorthand.canonical) or CANONICAL_NAMES[lookup] or rawType
    else
        error("DSL.build: invalid node type", 2)
    end

    local isContainerLike = canonicalType == "Container" or canonicalType == "Window" or canonicalType == "Element"
    local isWindow = canonicalType == "Window"
    local isTabs = canonicalType == "Tabs"
    local isAccordion = canonicalType == "Accordion"
    local isCarousel = canonicalType == "Carousel"
    local isListView = canonicalType == "ListView"
    local isMenu = canonicalType == "Menu"
    local isMenuBar = canonicalType == "MenuBar"
    local isRowView = canonicalType == "List" or canonicalType == "Tree" or canonicalType == "Table" or canonicalType == "RowView"

    -- Build clean constructor props
    local props = {}
    local layoutProps = spec.layoutProps and deepCopy(spec.layoutProps) or nil
    local events = {}

    if shorthand then
        if shorthand.transparent ~= nil and spec.transparent == nil then
            -- If the user explicitly supplied a `bg` or `skin` or `paint` in `style`, keep transparent = false
            local hasExplicitBg = type(spec.style) == "table" and (spec.style.bg ~= nil or spec.style.skin ~= nil or spec.style.paint ~= nil)
            if not hasExplicitBg then
                props.transparent = shorthand.transparent
            end
        end
        if shorthand.overflow ~= nil and spec.overflow == nil then
            props.overflow = shorthand.overflow
        end
        if shorthand.hittable ~= nil and spec.hittable == nil then
            props.hittable = shorthand.hittable
        end
        if shorthand.grow ~= nil and spec.grow == nil and not (layoutProps and layoutProps.grow) then
            layoutProps = layoutProps or {}
            layoutProps.grow = shorthand.grow
        end
    end

    for k, v in pairs(spec) do
        if type(k) == "number" then
            -- Array part handled as children below
        elseif META_KEYS[k] then
            -- Handled explicitly below
        elseif k == "w" or k == "width" then
            if v == "auto" then
                layoutProps = layoutProps or {}
                layoutProps.width = "auto"
            elseif type(v) == "number" then
                if k == "w" or props.w == nil then props.w = v end
            end
        elseif k == "h" or k == "height" then
            if v == "auto" then
                layoutProps = layoutProps or {}
                layoutProps.height = "auto"
            elseif type(v) == "number" and not isAccordion then
                if k == "h" or props.h == nil then props.h = v end
            elseif type(v) == "number" and isAccordion and k == "h" then
                props.h = v
            end
        elseif k:sub(1, 2) == "on" and #k > 2 and k:sub(3, 3):match("%u")
            and k ~= "onDestroy" and k ~= "onThemeChanged" then
            local evName = k:sub(3):lower()
            events[evName] = v
        elseif FLEX_ONLY_KEYS[k] or GRID_ONLY_KEYS[k] then
            -- Consumed by layout engine configuration
        elseif isContainerLike and (k == "gap" or k == "align" or k == "wrap" or k == "columns" or k == "rows") then
            -- Consumed by container layout configuration
        elseif (isTabs and k == "tabs") or (isAccordion and k == "sections") or (isCarousel and (k == "slides" or k == "index" or k == "selected")) then
            -- Handled after construction
        elseif isRowView and k == "selected" then
            -- Handled after construction
        else
            props[k] = deepCopy(v)
        end
    end

    -- Merge top-level layoutProps shorthands
    for _, lk in ipairs(LAYOUT_PROP_KEYS) do
        if spec[lk] ~= nil then
            if isWindow and (lk == "minW" or lk == "maxW" or lk == "minH" or lk == "maxH") then
                props[lk] = spec[lk]
            else
                layoutProps = layoutProps or {}
                if layoutProps[lk] == nil then
                    layoutProps[lk] = deepCopy(spec[lk])
                end
            end
        end
    end
    if layoutProps then
        props.layoutProps = layoutProps
    end

    if spec.id then
        props.id = spec.id
        if not props.name then props.name = spec.id end
    end
    if spec.class or spec.classes then
        props.class = spec.class or spec.classes
    end

    -- Instantiate the element
    local el
    local wantModal = false
    if isWindow and ctx and (parent == nil or parent == ctx.root or parent == ctx.windowManager) and (not opts or opts.attach ~= false) then
        if props.modal then
            wantModal = true
            props.modal = nil
        end
        el = ctx:createWindow(props)
    else
        el = widgetClass.new(props)
    end
    el._dslType = canonicalType
    if shorthand and normRaw then
        el._dslAlias = normRaw
    end

    -- Register id / ref
    if spec.id then
        el.id = spec.id
        refs[spec.id] = el
    end
    if type(spec.ref) == "string" then
        refs[spec.ref] = el
    elseif type(spec.ref) == "function" then
        spec.ref(el)
    end

    -- Resolve Menu / MenuBar / contextMenu string actions
    if isMenu and type(el.items) == "table" then
        el.items = resolveMenuItems(el.items, opts, refs, el)
    elseif isMenuBar and type(el.menus) == "table" then
        for _, m in ipairs(el.menus) do
            if type(m.items) == "table" then
                m.items = resolveMenuItems(m.items, opts, refs, el)
            end
        end
    end
    if type(el.contextMenu) == "table" and not el.contextMenu.isOpen then
        el.contextMenu = resolveMenuItems(el.contextMenu, opts, refs, el)
    end

    -- Configure layout engine
    local layoutSpec = spec.layout or (shorthand and shorthand.layout) or nil
    if not layoutSpec and spec.layout ~= false and spec.layout ~= "none" and isContainerLike then
        if spec.columns or spec.rows then
            layoutSpec = "grid"
        elseif spec.direction or spec.gap or spec.justify or spec.align or spec.wrap then
            layoutSpec = "flex"
        else
            local hasManualPos = false
            if type(spec.children) == "table" then
                for i = 1, #spec.children do
                    local c = spec.children[i]
                    if type(c) == "table" and (c.x ~= nil or c.y ~= nil) then
                        hasManualPos = true
                        break
                    end
                end
            end
            if not hasManualPos then
                for i = (positionalType and 2 or 1), #spec do
                    local c = spec[i]
                    if type(c) == "table" and (c.x ~= nil or c.y ~= nil) then
                        hasManualPos = true
                        break
                    end
                end
            end
            if not hasManualPos and ((type(spec.children) == "table" and #spec.children > 0) or #spec >= (positionalType and 2 or 1)) then
                layoutSpec = "vbox"
            end
        end
    end
    if layoutSpec and layoutSpec ~= "none" then
        if isListView and el.content then
            applyDeclarativeLayout(el.content, layoutSpec, spec, true)
        else
            applyDeclarativeLayout(el, layoutSpec, spec, isContainerLike)
        end
    end

    -- Auto-measure layout containers along axes without an explicit size or flex grow
    if isContainerLike and not isWindow and normRaw ~= "spacer" and el.layoutEngine then
        local isScrollX = props.overflow == "auto" or props.overflow == "scroll"
            or props.overflowX == "auto" or props.overflowX == "scroll"
        local isScrollY = props.overflow == "auto" or props.overflow == "scroll"
            or props.overflowY == "auto" or props.overflowY == "scroll"
        local hasGrow = layoutProps and layoutProps.grow ~= nil and layoutProps.grow > 0
        if not isScrollX and spec.w == nil and spec.width == nil and not (layoutProps and layoutProps.width ~= nil) and not hasGrow then
            el._autoW = true
        end
        if not isScrollY and spec.h == nil and spec.height == nil and not (layoutProps and layoutProps.height ~= nil) and not hasGrow then
            el._autoH = true
        end
    end

    -- Attach to parent (if not already attached by createWindow)
    if parent and el.parent ~= parent and not (isWindow and el.parent == (ctx and ctx.windowManager)) then
        if parent.isListView or canonicalType == "ListView" and parent.addItem then
            parent:addItem(el)
        else
            parent:add(el)
        end
    end

    -- Collect children from `spec.children` and/or array part
    local childSpecs = {}
    if type(spec.children) == "table" then
        for i = 1, #spec.children do childSpecs[#childSpecs + 1] = spec.children[i] end
    end
    local startIdx = positionalType and 2 or 1
    for i = startIdx, #spec do
        if type(spec[i]) == "table" then
            childSpecs[#childSpecs + 1] = spec[i]
        end
    end

    -- Special composite children handling (Tabs, Accordion, Carousel, ListView, standard Elements)
    if isTabs then
        local tabList = {}
        if type(spec.tabs) == "table" then
            for i = 1, #spec.tabs do tabList[#tabList + 1] = spec.tabs[i] end
        end
        for i = 1, #childSpecs do tabList[#tabList + 1] = childSpecs[i] end
        for i, t in ipairs(tabList) do
            if type(t) == "string" then
                el:addTab(t)
            elseif type(t) == "table" then
                local title = t.title or t.text or (type(t[1]) == "string" and normalizeTypeName(t[1]) ~= "tab" and t[1]) or ("Tab " .. i)
                local content = buildContainerBlock(t, opts, refs, ctx)
                el:addTab(title, content, nil, t.icon)
                if t.closable ~= nil then el:setTabClosable(i, t.closable) end
                if t.enabled ~= nil then el:setTabEnabled(i, t.enabled) end
            end
        end
        if type(spec.selected) == "number" then
            el:select(spec.selected)
        end
    elseif isAccordion then
        local secList = {}
        if type(spec.sections) == "table" then
            for i = 1, #spec.sections do secList[#secList + 1] = spec.sections[i] end
        end
        for i = 1, #childSpecs do secList[#secList + 1] = childSpecs[i] end
        for i, s in ipairs(secList) do
            if type(s) == "table" then
                local title = s.title or s.text or ("Section " .. i)
                local content = buildContainerBlock(s, opts, refs, ctx)
                el:addSection(title, content, {
                    open = s.open,
                    height = s.height,
                    enabled = s.enabled,
                    icon = s.icon,
                })
            end
        end
    elseif isCarousel then
        local slideList = {}
        if type(spec.slides) == "table" then
            for i = 1, #spec.slides do slideList[#slideList + 1] = spec.slides[i] end
        end
        for i = 1, #childSpecs do slideList[#slideList + 1] = childSpecs[i] end
        for _, s in ipairs(slideList) do
            local slideEl = buildNode(s, opts, refs, ctx, nil)
            if slideEl then el:addSlide(slideEl) end
        end
        local initSlide = spec.index or spec.selected
        if type(initSlide) == "number" then
            el:select(initSlide, false)
        end
    elseif isListView then
        for _, cSpec in ipairs(childSpecs) do
            local childEl = buildNode(cSpec, opts, refs, ctx, nil)
            if childEl then el:addItem(childEl) end
        end
    else
        for _, cSpec in ipairs(childSpecs) do
            local childEl = buildNode(cSpec, opts, refs, ctx, el)
            if childEl and childEl.parent ~= el and not (childEl._dslType == "Window" and ctx and childEl.parent == ctx.windowManager) then
                el:add(childEl)
            end
        end
    end

    -- Initial selection on RowView (List, Tree, Table)
    if isRowView and spec.selected ~= nil then
        if type(spec.selected) == "table" then
            for _, idx in ipairs(spec.selected) do
                el:select(idx, "toggle")
            end
        elseif type(spec.selected) == "number" then
            el:select(spec.selected)
        end
    end

    -- Tooltip attachment
    if spec.tooltip then
        local Tooltip = getWidgetClass("tooltip")
        if type(spec.tooltip) == "string" then
            Tooltip.attach(el, spec.tooltip)
        elseif type(spec.tooltip) == "table" and spec.tooltip.text then
            Tooltip.attach(el, spec.tooltip.text, { delay = spec.tooltip.delay })
        end
    end

    -- Two-way state binding (`bind`)
    local state = opts and (opts.state or opts.data) or nil
    if spec.bind then
        setupBinding(el, spec.bind, state)
    elseif state and spec.id and getStatePath(state, spec.id) ~= nil then
        -- If `state` has a key matching `id` and no explicit value was given in `spec`, initialize from `state`
        if spec.value == nil and spec.checked == nil and spec.text == nil and spec.selected == nil then
            DSL.setElementValue(el, getStatePath(state, spec.id), true)
        end
    end

    -- Event listeners (`on`, `events`, and `on<Event>`)
    local function attachEvents(tbl)
        if type(tbl) ~= "table" then return end
        for evType, handlerSpec in pairs(tbl) do
            local fn = resolveHandler(handlerSpec, opts, refs)
            if fn then
                el:on(evType, function(ev)
                    return fn(ev, el)
                end)
            end
        end
    end
    attachEvents(spec.on)
    attachEvents(spec.events)
    attachEvents(events)

    -- Keyboard shortcuts (`shortcuts`)
    if type(spec.shortcuts) == "table" then
        local targetCtx = ctx or el:getContext()
        if targetCtx and targetCtx.keyboard then
            local scope = (isWindow or el.focusScope) and el or nil
            if #spec.shortcuts > 0 then
                for _, sc in ipairs(spec.shortcuts) do
                    if type(sc) == "table" and sc.key and sc.action then
                        local fn = resolveHandler(sc.action, opts, refs)
                        if fn then
                            targetCtx.keyboard:bind(sc.key, function(ev) return fn(ev, el) end, {
                                scope = sc.scope or scope,
                                repeatable = sc.repeatable,
                            })
                        end
                    end
                end
            else
                for combo, actionSpec in pairs(spec.shortcuts) do
                    if type(combo) == "string" then
                        local fn = resolveHandler(actionSpec, opts, refs)
                        if fn then
                            targetCtx.keyboard:bind(combo, function(ev) return fn(ev, el) end, {
                                scope = scope,
                            })
                        end
                    end
                end
            end
        end
    end

    -- Activate modal window after children exist so initial focus lands inside the window
    if wantModal and el.setModal then
        el:setModal(true)
    end

    return el
end

---------------------------------------------------------------------------
-- Public API: build, fromJSON, load, query
---------------------------------------------------------------------------

---Builds a GUI element tree from a Lua table specification (or inline JSON string).
---@param spec GUI.NodeSpec|GUI.NodeSpec[]|string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function DSL.build(spec, opts)
    if type(spec) == "string" then
        local trimmed = spec:match("^%s*(.-)%s*$")
        if trimmed:sub(1, 1) == "{" or trimmed:sub(1, 1) == "[" or trimmed:sub(1, 2) == "//" or trimmed:sub(1, 2) == "/*" then
            return DSL.fromJSON(spec, opts)
        else
            return DSL.load(spec, opts)
        end
    end
    assert(type(spec) == "table", "DSL.build: spec must be a table or JSON/file string")

    opts = opts or {}
    ---@type table<string, GUI.Element>
    local refs = opts.refs or {}
    ---@type GUI.Element|nil
    local parent = opts.parent
    ---@type GUI.Context|nil
    local ctx = opts.context or (parent and parent:getContext()) or nil

    -- Check if `spec` is a pure array of multiple root nodes: `{ { type = "Window", ... }, { type = "Window", ... } }`
    local isNodeList = (#spec > 0 and type(spec[1]) == "table" and spec.type == nil and spec.widget == nil and spec.kind == nil)

    ---@type GUI.Element
    local root
    if isNodeList then
        local host = parent or (ctx and opts.attach ~= false and ctx.root) or getWidgetClass("container").new({ transparent = true })
        for i = 1, #spec do
            local child = buildNode(spec[i], opts, refs, ctx, host)
            if child and child.parent ~= host and not (child._dslType == "Window" and ctx and child.parent == ctx.windowManager) then
                host:add(child)
            end
        end
        root = host
    elseif parent and spec.type == nil and spec.widget == nil and spec.kind == nil and type(spec[1]) ~= "string" then
        -- Applying layout / properties / children directly onto an existing `parent`
        if spec.layout or spec.direction or spec.gap or spec.columns or spec.rows then
            applyDeclarativeLayout(parent, spec.layout or ((spec.columns or spec.rows) and "grid" or "flex"), spec, true)
        end
        if spec.padding ~= nil then parent:setPadding(spec.padding) end
        if spec.borderWidth ~= nil then parent:setBorderWidth(spec.borderWidth) end
        if type(spec.style) == "table" then
            parent.style = parent.style or {}
            for k, v in pairs(spec.style) do parent.style[k] = deepCopy(v) end
        end
        local kids = spec.children or {}
        for _, childSpec in ipairs(kids) do
            local child = buildNode(childSpec, opts, refs, ctx, parent)
            if child and child.parent ~= parent and not (child._dslType == "Window" and ctx and child.parent == ctx.windowManager) then
                parent:add(child)
            end
        end
        root = parent
    else
        local attachTarget = parent or (ctx and opts.attach ~= false and ctx.root) or nil
        root = buildNode(spec, opts, refs, ctx, attachTarget)
    end

    if root then
        if root.refs then
            for k, v in pairs(refs) do root.refs[k] = v end
        else
            root.refs = refs
        end
    end

    return root, refs
end

---Parses a JSON / JSONC string and builds the GUI element tree.
---@param jsonStr string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function DSL.fromJSON(jsonStr, opts)
    local spec = JSON.decode(jsonStr)
    return DSL.build(spec, opts)
end

local function readFileContent(path)
    if love and love.filesystem and love.filesystem.getInfo then
        local info = love.filesystem.getInfo(path)
        if info then
            local content, err = love.filesystem.read(path)
            if not content then error("DSL.load: failed to read '" .. path .. "': " .. tostring(err), 2) end
            return content, true
        end
    end
    local f, err = io.open(path, "rb")
    if not f then return nil, false, err end
    local content = f:read("*a")
    f:close()
    return content, false
end

---Reads and parses a layout file (`.json`, `.jsonc`, or `.lua`) into a raw specification table without building elements.
---@param path string
---@param opts? GUI.BuildOptions
---@return table spec
---@return string resolvedPath
function DSL.readSpec(path, opts)
    assert(type(path) == "string" and path ~= "", "DSL.load: path must be a non-empty string")
    local resolved = path
    local content, _, readErr = readFileContent(resolved)
    if not content and not path:match("%.%w+$") then
        -- Try .lua, .json, .jsonc extensions, or module dot-path
        local slashPath = path:gsub("%.", "/")
        for _, candidate in ipairs({ path .. ".lua", path .. ".json", path .. ".jsonc", slashPath .. ".lua", slashPath .. ".json" }) do
            content = readFileContent(candidate)
            if content then
                resolved = candidate
                break
            end
        end
    end
    if not content then
        error("DSL.load: could not find or read layout file '" .. path .. "'" .. (readErr and (" (" .. tostring(readErr) .. ")") or ""), 2)
    end

    local ext = resolved:match("%.(%w+)$")
    ext = ext and ext:lower() or nil

    if ext == "json" or ext == "jsonc" or (not ext and content:match("^%s*[{[]")) then
        return JSON.decode(content), resolved
    else
        local fn, loadErr = loadChunk(content, "@" .. resolved)
        if not fn then error("DSL.load: syntax error in '" .. resolved .. "': " .. tostring(loadErr), 2) end
        if opts and opts.env and setfenv then
            local env = setmetatable({}, {
                __index = function(_, k)
                    if opts.env[k] ~= nil then return opts.env[k] end
                    return _G[k]
                end,
            })
            setfenv(fn, env)
        end
        local res = fn(opts)
        if type(res) == "function" then
            res = res(opts)
        end
        assert(type(res) == "table", "DSL.load: Lua layout file '" .. resolved .. "' must return a table")
        return res, resolved
    end
end

---Loads a layout from a `.lua`, `.json`, or `.jsonc` file and builds the GUI element tree.
---@param path string
---@param opts? GUI.BuildOptions
---@return GUI.Element root
---@return table<string, GUI.Element> refs
function DSL.load(path, opts)
    opts = opts or {}
    local spec, resolved = DSL.readSpec(path, opts)
    local dir = resolved:match("^(.*)[/\\][^/\\]+$")
    local buildOpts = opts
    if dir and opts.baseDir == nil then
        buildOpts = {}
        for k, v in pairs(opts) do buildOpts[k] = v end
        buildOpts.baseDir = dir
    end
    return DSL.build(spec, buildOpts)
end

---------------------------------------------------------------------------
-- Tree Querying (`getById`, `query`, `queryAll`)
---------------------------------------------------------------------------

local function hasClass(el, clsName)
    local c = el.class
    if type(c) == "string" then
        if c == clsName then return true end
        for token in c:gmatch("%S+") do
            if token == clsName then return true end
        end
    elseif type(c) == "table" then
        for _, item in ipairs(c) do
            if item == clsName then return true end
        end
    end
    return el.styleName == clsName
end

local function matchesSimpleSelector(el, sel)
    if type(sel) == "function" then return sel(el) and true or false end
    if type(sel) ~= "string" or sel == "" or sel == "*" then return true end

    local typePart = sel:match("^([%w_%-]+)")
    local idPart = sel:match("#([%w_%-]+)")
    local classIter = sel:gmatch("%.([%w_%-]+)")

    if typePart then
        local normTarget = normalizeTypeName(typePart)
        local elType = normalizeTypeName(el._dslType or "")
        local elAlias = normalizeTypeName(el._dslAlias or "")
        local elStyle = normalizeTypeName(el.styleName or "")
        if elType ~= normTarget and elAlias ~= normTarget and elStyle ~= normTarget then
            local targetCls = getWidgetClass(normTarget)
            if not (targetCls and getmetatable(el) == targetCls) then
                return false
            end
        end
    end
    if idPart then
        if el.id ~= idPart and el.name ~= idPart then return false end
    end
    for clsName in classIter do
        if not hasClass(el, clsName) then return false end
    end
    return true
end

local function parseSelectorParts(selector)
    local parts = {}
    for token in selector:gmatch("%S+") do
        parts[#parts + 1] = token
    end
    return parts
end

---Finds the first element in `root`'s subtree with `id` (or `name`) equal to `id`.
---@param root GUI.Element
---@param id string
---@return GUI.Element|nil
function DSL.getById(root, id)
    if not root or root._destroyed or not id then return nil end
    if root.id == id or root.name == id then return root end
    if root.refs and root.refs[id] then
        local r = root.refs[id]
        if not r._destroyed and (r == root or r:isDescendantOf(root)) then
            return r
        end
    end
    for _, child in ipairs(root.children) do
        local found = DSL.getById(child, id)
        if found then return found end
    end
    return nil
end

---Finds all elements in `root`'s subtree matching `selector` (`"#id"`, `".class"`, `"Button"`, `"#panel Button.primary"`, or predicate `fn(el)`).
---@param root GUI.Element
---@param selector string|fun(el: GUI.Element): boolean
---@param firstOnly? boolean
---@return GUI.Element[]
function DSL.queryAll(root, selector, firstOnly)
    local results = {}
    if not root or root._destroyed or not selector then return results end

    if type(selector) == "function" then
        local function visitFn(el)
            if selector(el) then
                results[#results + 1] = el
                if firstOnly then return true end
            end
            for _, child in ipairs(el.children) do
                if visitFn(child) then return true end
            end
            return false
        end
        visitFn(root)
        return results
    end

    local parts = parseSelectorParts(tostring(selector))
    local nParts = #parts
    if nParts == 0 then return results end

    local function search(el, partIdx)
        local matched = matchesSimpleSelector(el, parts[partIdx])
        local nextIdx = partIdx
        if matched then
            if partIdx == nParts then
                results[#results + 1] = el
                if firstOnly then return true end
            else
                nextIdx = partIdx + 1
            end
        end
        for _, child in ipairs(el.children) do
            if search(child, nextIdx) then return true end
        end
        return false
    end

    search(root, 1)
    return results
end

---Finds the first element in `root`'s subtree matching `selector`.
---@param root GUI.Element
---@param selector string|fun(el: GUI.Element): boolean
---@return GUI.Element|nil
function DSL.query(root, selector)
    if type(selector) == "string" and selector:match("^#[%w_%-]+$") then
        return DSL.getById(root, selector:sub(2))
    end
    return DSL.queryAll(root, selector, true)[1]
end

return DSL
