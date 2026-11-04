-- Widget gallery: top bar (theme), categories on the left, one page per topic and
-- status bar. Each page is a scrollable Container with "cards" (one per widget/group).
-- Use: local app = require("love-gui.examples.showcase").build(gui); app:resize(w, h)
local GUI = require("love-gui")
local Samples = require("love-gui.examples.sample_images")
local Shaders = require("love-gui.examples.sample_shaders")
local Stats = require("love-gui.render.stats")

local Showcase = {}

local AUTO = { height = "auto" }

-- Title in the theme's accent color (readable in any theme).
local function heading(text, size, props)
    props = props or {}
    props.text = text
    props.layoutProps = props.layoutProps or AUTO
    props.style = { fg = "@heading", fontSize = size }
    return GUI.Label.new(props)
end

-- Stage of the "Box model" example: a Container that paints the box layers (devtools style).
local BoxStage = GUI.Container:extend()
BoxStage.colors = {
    border = { 0.95, 0.80, 0.25 }, padding = { 0.35, 0.80, 0.40 },
    content = { 0.30, 0.55, 0.95 }, margin = { 0.95, 0.55, 0.20 },
}

local function fill(r, x, y, w, h, c, a)
    if w > 0 and h > 0 then r:rect(x, y, w, h, { c[1], c[2], c[3], a }) end
end

-- Frame with thicknesses l, t, rt, b inside the rectangle (x, y, w, h).
local function frame(r, x, y, w, h, l, t, rt, b, c, a)
    fill(r, x, y, w, t, c, a)
    fill(r, x, y + h - b, w, b, c, a)
    fill(r, x, y + t, l, h - t - b, c, a)
    fill(r, x + w - rt, y + t, rt, h - t - b, c, a)
end

function BoxStage:drawSelf(r, x, y)
    GUI.Container.drawSelf(self, r, x, y)
    local C = BoxStage.colors
    local bw, pad = self.borderWidth or 0, self.padding or 0
    frame(r, x, y, self.w, self.h, bw, bw, bw, bw, C.border, 0.75)
    frame(r, x + bw, y + bw, self.w - 2 * bw, self.h - 2 * bw, pad, pad, pad, pad, C.padding, 0.35)
    local cx, cy, cw, ch = self:getContentRect()
    fill(r, x + cx, y + cy, cw, ch, C.content, 0.18)
    local b, m = self.itemB, self.itemB.margin or 0
    frame(r, x + b.x - m, y + b.y - m, b.w + 2 * m, b.h + 2 * m, m, m, m, m, C.margin, 0.55)
end

-- Shows the measures computed by the layout (updates only when they change).
function BoxStage:updateSelf()
    local _, _, cw, ch = self:getContentRect()
    local b = self.itemB
    local text = string.format("box %d×%d · content %d×%d · item B: x=%d y=%d %d×%d",
        self.w, self.h, cw, ch, b.x, b.y, b.w, b.h)
    if text ~= self._readoutText then
        self._readoutText = text
        self.readout:setText(text)
    end
end

-- Stage of the "Touch controls" page: a tiny game field. The player is moved by the joystick, aimed by the look pad
-- and reacts to the buttons, so the controls can be felt without a real game.
local TouchStage = GUI.Container:extend()

local FIELD, GRID, SHADOW, WHITE = { 0.1, 0.14, 0.12, 1 }, { 1, 1, 1, 0.05 }, { 0, 0, 0, 0.3 }, { 1, 1, 1, 0.9 }
local FX_LIFE = 0.45

function TouchStage:create(props)
    local el = GUI.Container.create(self, props)
    el.px, el.py = 160, 140
    el.aim = -math.pi / 2
    el.hop = 0
    el.color = { 0.35, 0.65, 1 }
    el.fx = {}
    el._c, el._pts = { 1, 1, 1, 1 }, { 0, 0, 0, 0 } -- scratch color and line points, reused every frame
    return el
end

-- Short visual effect at the player: "ring" (expanding circle) or "shot" (line along the aim).
function TouchStage:burst(kind, color)
    self.fx[#self.fx + 1] = { kind = kind, t = 0, x = self.px, y = self.py, aim = self.aim, color = color or { 1, 1, 1 } }
end

function TouchStage:updateSelf(dt)
    if self.w < 32 or self.h < 32 then return end -- not laid out yet
    if not self._placed then
        self._placed = true
        self.px, self.py = self.w / 2, self.h / 2
    end
    local vx, vy = self.stick:getVector()
    local speed = 60 + 280 * self.throttle.value
    self.px = math.min(math.max(self.px + vx * speed * dt, 16), math.max(self.w - 16, 16))
    self.py = math.min(math.max(self.py + vy * speed * dt, 16), math.max(self.h - 16, 16))
    self.hop = math.max(0, self.hop - dt * 2.5)
    for i = #self.fx, 1, -1 do
        local f = self.fx[i]
        f.t = f.t + dt
        if f.t > FX_LIFE then table.remove(self.fx, i) end
    end
    -- Few distinct strings (0.1 steps, 10 px/s, 5 degrees) and plain assignment: `setText` would relayout the tree.
    local r = self.readout
    r.stick.text = string.format("stick %+.1f, %+.1f", vx, vy)
    r.speed.text = string.format("speed %d px/s", math.floor(speed / 10 + 0.5) * 10)
    r.aim.text = string.format("aim %d°", math.floor(math.deg(self.aim) / 5 + 0.5) * 5 % 360)
end

function TouchStage:drawSelf(r, x, y)
    GUI.Container.drawSelf(self, r, x, y)
    r:rect(x, y, self.w, self.h, FIELD)
    for gx = 0, self.w, 40 do r:rect(x + gx, y, 1, self.h, GRID) end
    for gy = 0, self.h, 40 do r:rect(x, y + gy, self.w, 1, GRID) end

    local clipped = r:pushClip(x, y, self.w, self.h) -- rings and shots must not leak out of the field
    local px, py = x + self.px, y + self.py
    local lift = math.sin(self.hop * math.pi) * 26
    r:circle(px, py + 10, 12, SHADOW)
    local c, pts = self._c, self._pts
    for _, f in ipairs(self.fx) do
        local k = f.t / FX_LIFE
        c[1], c[2], c[3], c[4] = f.color[1], f.color[2], f.color[3], 1 - k
        if f.kind == "ring" then
            r:circle(x + f.x, y + f.y, 16 + 50 * k, c, 3)
        else
            local x0, y0 = x + f.x + math.cos(f.aim) * 20, y + f.y + math.sin(f.aim) * 20
            pts[1], pts[2] = x0, y0
            pts[3], pts[4] = x0 + math.cos(f.aim) * 220 * k, y0 + math.sin(f.aim) * 220 * k
            r:line(pts, c, 4)
        end
    end
    r:circle(px, py - lift, 14, self.color)
    pts[1], pts[2] = px, py - lift
    pts[3], pts[4] = px + math.cos(self.aim) * 30, py - lift + math.sin(self.aim) * 30
    r:line(pts, WHITE, 3)
    if clipped then r:popClip() end
end

-- ---------------------------------------------------------------------------------------------
-- Layout builders

-- Transparent horizontal row (children with their own height, vertically centered).
local function row(parent, gap)
    local r = GUI.Container.new({ transparent = true, layoutProps = AUTO })
    r:setLayout("flex", { direction = "row", gap = gap or 8, align = "center" })
    parent:add(r)
    return r
end

local function autoW(props)
    props.layoutProps = { width = "auto", height = "auto" }
    return props
end

-- Card: panel with a title, short description and a column body.
local function card(parent, title, hint)
    local c = GUI.Container.new({ layoutProps = AUTO })
    c:setLayout("flex", { direction = "column", gap = 8, padding = 12 })
    c:add(heading(title))
    if hint then
        c:add(GUI.Label.new({ text = hint, wrap = true, layoutProps = AUTO, style = { fg = "@textDisabled" } }))
    end
    c:add(GUI.Separator.new())
    parent:add(c)
    return c
end

-- Scrollable page (column of cards).
local function page(title, subtitle)
    local p = GUI.Container.new({ transparent = true, overflow = "auto", layoutProps = { grow = 1 }, visible = false })
    p:setLayout("flex", { direction = "column", gap = 12, padding = 14 })
    p:add(heading(title, 20))
    p:add(GUI.Label.new({ text = subtitle, wrap = true, layoutProps = AUTO }))
    return p
end

-- ---------------------------------------------------------------------------------------------

function Showcase.build(gui)
    local THEMES = GUI.Theme.list()
    local current = 1
    for i, t in ipairs(THEMES) do if t == gui.theme.name then current = i end end
    local app = GUI.Container.new({ transparent = true, w = gui.root.w, h = gui.root.h })
    app:setLayout("flex", { direction = "column", gap = 0 })
    gui:add(app)

    local status
    local function say(text) if status then status:setText(text) end end

    -- Top bar -----------------------------------------------------------------------------
    local top = GUI.Container.new({ layoutProps = { height = 40 } })
    top:setLayout("flex", { direction = "row", gap = 8, padding = { left = 12, top = 6, right = 12, bottom = 6 }, align = "center" })
    top:add(heading("love-gui", nil, { layoutProps = { width = "auto", height = "auto" } }))
    top:add(GUI.Label.new({ text = "widget gallery", layoutProps = { grow = 1, height = "auto" },
        style = { fg = "@textDisabled" } }))
    local win = love.window
    if win and win.getVSync and win.setVSync then
        local vs = top:add(GUI.Checkbox.new({ text = "VSync", checked = win.getVSync() ~= 0,
            layoutProps = { width = "auto", height = "auto" } }))
        vs:on("change", function(ev)
            win.setVSync(ev.value and 1 or 0)
            say("VSync: " .. (ev.value and "on" or "off"))
        end)
    end
    top:add(GUI.Label.new({ text = "Theme", layoutProps = { width = "auto", height = "auto" } }))
    local themeDD = top:add(GUI.Dropdown.new({ options = THEMES, selected = current, layoutProps = { width = 120, height = "auto" } }))
    themeDD:on("change", function(ev) gui:setTheme(ev.item); say("Theme:" .. ev.item) end)
    app:add(top)

    -- Body: categories | pages --------------------------------------------------------------
    local body = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    body:setLayout("flex", { direction = "row", gap = 0 })
    app:add(body)

    local pages, names = {}, {}
    local nav = GUI.List.new({ layoutProps = { width = 180 } })
    body:add(nav)
    local stage = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
    stage:setLayout("flex", { direction = "row" })
    body:add(stage)

    local function addPage(p, label)
        pages[#pages + 1] = p
        names[#names + 1] = label
        stage:add(p)
    end

    -- Page: Home -----------------------------------------------------------------------------
    do
        local p = page("Home", "GUI library for LÖVE 12. Pick a category on the left to see the widgets live, switch the theme in the top bar, use F12 for debug mode, and read the project documentation below.")
        local k = card(p, "Keyboard", "Tab / Shift+Tab move between controls; Enter and Space activate; arrows adjust sliders, lists and menus.")
        local r = row(k)
        r:add(GUI.Button.new(autoW({ text = "Try Tab" })))
        r:add(GUI.Checkbox.new(autoW({ text = "and Space" })))

        -- Documentation reader: the project's own .md files, rendered by GUI.Markdown.
        local DOCS = {
            { "Wiki Portal", "love-gui/docs/README.md" },
            { "Getting started", "love-gui/docs/guides/getting-started.md" },
            { "Tutorial (11 apps)", "love-gui/docs/tutorial.md" },
            { "Architecture", "love-gui/docs/guides/architecture-lifecycle.md" },
            { "Layouts Guide", "love-gui/docs/guides/layouts.md" },
            { "Events & Input", "love-gui/docs/guides/events-and-input.md" },
            { "Windows & Docking", "love-gui/docs/guides/windows-and-docking.md" },
            { "Theming & Styling", "love-gui/docs/guides/theming-and-styling.md" },
            { "Keyboard & Gamepad", "love-gui/docs/guides/keyboard-gamepad-touch.md" },
            { "Declarative UI", "love-gui/docs/guides/declarative-ui.md" },
            { "Custom Widgets", "love-gui/docs/guides/custom-widgets.md" },
            { "Testing & Debug", "love-gui/docs/guides/testing-and-debug.md" },
            { "API: Index", "love-gui/docs/api/index.md" },
            { "API: Core", "love-gui/docs/api/core.md" },
            { "API: Layouts", "love-gui/docs/api/layouts.md" },
            { "API: Basic Widgets", "love-gui/docs/api/widgets-basic.md" },
            { "API: Inputs", "love-gui/docs/api/widgets-inputs.md" },
            { "API: Containers", "love-gui/docs/api/widgets-containers.md" },
            { "API: Data Widgets", "love-gui/docs/api/widgets-data.md" },
            { "API: Menus & Bars", "love-gui/docs/api/widgets-menus.md" },
            { "API: Advanced Widgets", "love-gui/docs/api/widgets-advanced.md" },
            { "API: Window & Docking", "love-gui/docs/api/window-docking.md" },
            { "Changelog", "love-gui/CHANGELOG.md" },
            { "Credits", "love-gui/CREDITS.md" },
        }
        local docIndex = {}
        local labels = {}
        for i, d in ipairs(DOCS) do docIndex[d[2]] = i; labels[i] = d[1] end

        local d = card(p, "Documentation", "Every guide in the repository, rendered with GUI.Markdown. Links between documents open here; drag to select, Ctrl+C to copy.")
        local reader = GUI.Container.new({ transparent = true, layoutProps = { height = 520 } })
        reader:setLayout("flex", { direction = "row", gap = 8 })
        d:add(reader)
        local docNav = reader:add(GUI.List.new({ layoutProps = { width = 170 } }))
        local view = reader:add(GUI.Markdown.new({ layoutProps = { grow = 1 } }))
        docNav:setItems(labels)

        local current
        local function openDoc(i)
            local doc = DOCS[i]
            if not doc then return false end
            local ok, loaded = pcall(function() return view:setFile(doc[2]) end)
            if not (ok and loaded) then
                view:setText("# " .. doc[1] .. "\n\nCould not read `" .. doc[2] .. "`. Run the gallery from the repository root (`love .`).")
            end
            current = i
            return true
        end

        -- Resolves a relative link ("../README.md#api", "tutorial.md") against the open document.
        local function resolve(url)
            local path = url:gsub("#.*$", "")
            if path == "" or path:match("^%a[%w+.-]*:") then return nil end
            local parts = {}
            local base = DOCS[current] and DOCS[current][2]:match("^(.*)/[^/]*$") or ""
            for seg in (base .. "/" .. path):gmatch("[^/]+") do
                if seg == ".." then parts[#parts] = nil elseif seg ~= "." then parts[#parts + 1] = seg end
            end
            return table.concat(parts, "/")
        end

        docNav:on("change", function(ev)
            local i = ev.indices[1]
            if i and i ~= current and openDoc(i) then say("Doc: " .. DOCS[i][1]) end
        end)
        view:on("link", function(ev)
            local target = resolve(ev.url)
            local i = target and docIndex[target]
            if i then
                docNav:select(i)
                openDoc(i)
                say("Doc: " .. DOCS[i][1])
            else
                say("Link: " .. ev.url)
            end
        end)
        docNav:select(1)
        openDoc(1)

        addPage(p, "Home")
    end

    -- Page: Buttons and selection ------------------------------------------------------------
    do
        local p = page("Buttons and selection", "Action and choice controls. All have normal, hover, pressed, focus and disabled states.")

        local c = card(p, "Button", "\"action\" event on click, Enter or Space. A disabled button fires nothing.")
        local r = row(c)
        local clicks = 0
        local b = r:add(GUI.Button.new(autoW({ text = "Click me" })))
        b:on("action", function() clicks = clicks + 1; b:setText("Clicks:" .. clicks); say("Button: " .. clicks .. " clicks") end)
        r:add(GUI.Button.new(autoW({ text = "Disabled", enabled = false })))
        local tip = r:add(GUI.Button.new(autoW({ text = "With tooltip" })))
        GUI.Tooltip.attach(tip, "Hover over the button")

        c = card(p, "ImageButton", "Buttons displaying Image/Quad with state support, toggle behavior, labels and tints.")
        r = row(c, 14)

        local ok, logo = pcall(love.graphics.newImage, "love-gui/examples/love2dlogo.png")
        local ib1 = r:add(GUI.ImageButton.new({
            image = logo,
            text = "LÖVE2D: Button",
            padding = 6,
            layoutProps = {width="auto", height=100}
        }))
        ib1:on("action", function() say("ImageButton: Clicked") end)

        local ib2 = r:add(GUI.ImageButton.new({
            image = logo,
            text = "LÖVE2D: Button with tint",
            padding = 6,
            layoutProps = {width="auto", height=100},
            tints = {
                normal = { 0.6, 0.6, 0.6, 1 },
                hover = {1, 1, 1, 1}
            },

        }))
        ib2:on("action", function() say("ImageButton: Clicked") end)

        r:add(GUI.ImageButton.new({ 
            image = logo,
            text = "LOVE2D: Disabled",
            enabled = false, padding = 6,
            layoutProps = {width="auto", height=100},
        }))

        c = card(p, "Checkbox and Toggle", "\"change\" event with ev.value.")
        r = row(c, 16)
        local cb = r:add(GUI.Checkbox.new(autoW({ text = "Checked", checked = true })))
        cb:on("change", function(ev) say("Checkbox: " .. tostring(ev.value)) end)
        r:add(GUI.Checkbox.new(autoW({ text = "Unchecked" })))
        r:add(GUI.Checkbox.new(autoW({ text = "Disabled", enabled = false, checked = true })))
        r = row(c, 16)
        local tg = r:add(GUI.Toggle.new(autoW({ text = "Fullscreen" })))
        tg:on("change", function(ev) say("Toggle: " .. (ev.value and "on" or "off")) end)
        r:add(GUI.Toggle.new(autoW({ text = "On", checked = true })))
        r:add(GUI.Toggle.new(autoW({ text = "Disabled", enabled = false })))

        c = card(p, "Radio", "Items in the same group are exclusive; different groups do not affect each other.")
        r = row(c, 16)
        for i, q in ipairs({ "Low", "Medium", "High" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = q, group = "quality", checked = i == 2 })))
            rd:on("change", function(ev) if ev.value then say("Quality:" .. q) end end)
        end
        -- Second group, independent from the first
        r = row(c, 16)
        for i, d in ipairs({ "Easy", "Normal", "Hard", "Nightmare" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = d, group = "difficulty", checked = i == 1 })))
            rd:on("change", function(ev) if ev.value then say("Difficulty:" .. d) end end)
        end
        -- Third group, with a disabled option and no initial selection
        r = row(c, 16)
        for _, s in ipairs({ "Small", "Medium", "Large" }) do
            local rd = r:add(GUI.Radio.new(autoW({ text = s, group = "size" })))
            rd:on("change", function(ev) if ev.value then say("Size:" .. s) end end)
        end
        r:add(GUI.Radio.new(autoW({ text = "Huge (unavailable)", group = "size", enabled = false })))

        c = card(p, "Badge", "Compact tags, status chips and count badges with presets, variants and dismissal.")

        -- Presets and variants showcase
        local r1 = row(c, 8)
        r1:add(GUI.Badge.new(autoW({ text = "Primary", kind = "primary" })))
        r1:add(GUI.Badge.new(autoW({ text = "Success", kind = "success", variant = "subtle", dot = true })))
        r1:add(GUI.Badge.new(autoW({ text = "Warning", kind = "warning", variant = "outline" })))
        r1:add(GUI.Badge.new(autoW({ text = "Danger", kind = "danger", icon = "cross" })))
        r1:add(GUI.Badge.new(autoW({ text = "Tag (pill=false)", pill = false, kind = "info" })))

        -- Interactive notification counter badge
        local rCount = row(c, 8)
        rCount:add(GUI.Label.new(autoW({ text = "Notification count:" })))
        local notifBadge = rCount:add(GUI.Badge.new(autoW({ count = 5, maxCount = 99, kind = "danger" })))
        local btnAdd1 = rCount:add(GUI.Button.new(autoW({ text = "+1" })))
        local btnAdd10 = rCount:add(GUI.Button.new(autoW({ text = "+10" })))
        local btnReset = rCount:add(GUI.Button.new(autoW({ text = "Reset" })))
        btnAdd1:on("action", function()
            local n = (notifBadge.count or 0) + 1
            notifBadge:setCount(n)
            say("Badge count: " .. n)
        end)
        btnAdd10:on("action", function()
            local n = (notifBadge.count or 0) + 10
            notifBadge:setCount(n)
            say("Badge count: " .. n)
        end)
        btnReset:on("action", function()
            notifBadge:setCount(0)
            say("Badge count reset")
        end)

        c:add(GUI.Separator.new())
        c:add(GUI.Label.new({ text = "Interactive Spawner (spawn badges in real time, click '×' to dismiss):", layoutProps = AUTO, style = { fg = "@textDisabled" } }))

        -- Tag Container (dynamic badges, wraps lines)
        local tagBox = GUI.Container.new({ transparent = true, layoutProps = AUTO })
        tagBox:setLayout("flex", { direction = "row", wrap = true, gap = 6, crossGap = 6 })
        c:add(tagBox)

        local pool = {
            { text = "Quest Completed", kind = "success", dot = true },
            { text = "Critical Hit!", kind = "danger", icon = "cross" },
            { text = "New Message", kind = "primary", variant = "subtle" },
            { text = "Server Online", kind = "success", variant = "subtle", dot = true },
            { text = "High Ping", kind = "warning", variant = "outline" },
            { text = "Level Up!", kind = "primary" },
            { text = "XP +250", kind = "info", variant = "subtle" },
            { text = "Low Mana", kind = "warning" },
            { text = "Rare Item", kind = "secondary", variant = "outline" },
            { text = "Achievement", kind = "primary", variant = "outline" },
            { text = "50% Discount", kind = "danger", variant = "subtle" },
            { text = "VIP", kind = "warning", dot = true },
        }

        local kinds = { "primary", "secondary", "success", "warning", "danger", "info" }
        local variants = { "filled", "subtle", "outline" }

        local function spawnBadge(props)
            props.closable = true
            props.layoutProps = { width = "auto", height = "auto" }
            local b = GUI.Badge.new(props)
            b:on("close", function()
                say("Dismissed badge: " .. (b.text or "badge"))
            end)
            b:on("action", function()
                say("Clicked badge: " .. (b.text or "badge"))
            end)
            tagBox:add(b)
            return b
        end

        -- Seed initial badges
        spawnBadge({ text = "LÖVE 12", kind = "primary" })
        spawnBadge({ text = "Interactive", kind = "success", dot = true })
        spawnBadge({ text = "v1.0.0", kind = "info", variant = "subtle" })
        spawnBadge({ text = "Dismissible", kind = "warning", variant = "outline" })

        -- Controls row
        local rControls = row(c, 8)
        local tagInput = rControls:add(GUI.TextInput.new({ placeholder = "Custom badge text...", layoutProps = { width = 180, height = "auto" } }))
        local btnAddTag = rControls:add(GUI.Button.new(autoW({ text = "Add" })))
        local btnSpawn = rControls:add(GUI.Button.new(autoW({ text = "Spawn Random" , icon= "dice"})))
        local btnClear = rControls:add(GUI.Button.new(autoW({ text = "Clear All" })))

        local function addCustomTag()
            local txt = tagInput:getText():match("^%s*(.-)%s*$")
            if txt and txt ~= "" then
                local k = kinds[math.random(#kinds)]
                local v = variants[math.random(#variants)]
                spawnBadge({ text = txt, kind = k, variant = v })
                tagInput:setText("")
                say("Spawned custom badge: " .. txt)
            end
        end

        tagInput:on("submit", addCustomTag)
        btnAddTag:on("action", addCustomTag)

        btnSpawn:on("action", function()
            local template = pool[math.random(#pool)]
            local copy = {}
            for k, val in pairs(template) do copy[k] = val end
            spawnBadge(copy)
            say("Spawned badge: " .. template.text)
        end)

        btnClear:on("action", function()
            local count = #tagBox.children
            while #tagBox.children > 0 do
                tagBox.children[#tagBox.children]:destroy()
            end
            say("Cleared " .. count .. " badges")
        end)

        addPage(p, "Buttons and selection")
    end

    -- Page: Inputs ---------------------------------------------------------------------------
    do
        local p = page("Inputs", "Text, numbers and continuous values.")

        local c = card(p, "TextInput", "Cursor, mouse/keyboard selection, Ctrl+C/X/V/Z/Y. Enter fires \"submit\".")
        local echo = GUI.Label.new({ text = "Type and press Enter", layoutProps = AUTO, style = { fg = "@textDisabled" } })
        local name = c:add(GUI.TextInput.new({ placeholder = "Name", layoutProps = AUTO }))
        name:on("submit", function() echo:setText("Submitted:" .. name:getText()); say("Submit: " .. name:getText()) end)
        c:add(GUI.TextInput.new({ placeholder = "Password", password = true, layoutProps = AUTO }))
        c:add(GUI.TextInput.new({ text = "Read only", readOnly = true, layoutProps = AUTO }))
        c:add(GUI.TextInput.new({ placeholder = "Maximum 8 characters", maxLength = 8, layoutProps = AUTO }))
        c:add(echo)

        c = card(p, "TextArea", "Multiline with automatic wrapping and scrolling.")
        local ta = c:add(GUI.TextArea.new({ rows = 5, placeholder = "Notes...", layoutProps = AUTO }))
        ta:setText("First line\nSecond line with text long enough to force automatic wrapping inside the area.\nThird line")

        c = card(p, "CodeEditor", "Syntax highlighting (Lua, JavaScript, JSON, XML/HTML, BBCode), line numbers, Tab/Shift+Tab, Enter with indentation and Ctrl+/ to comment.")
        local SAMPLES = {
            Lua = { "lua", 'local function fib(n)\n    if n < 2 then return n end -- base case\n    return fib(n - 1) + fib(n - 2)\nend\n\n--[[ block\n   comment ]]\nprint("fib(10) =", fib(10), 0xFF)' },
            JavaScript = { "js", 'const sum = (a, b) => a + b;\nconst re = /ab+c/gi;\n\n/* block\n   comment */\nclass Point {\n    constructor(x, y) { this.x = x; this.y = y; }\n}\nconsole.log(`sum: ${sum(1, 2)}`, new Point(1, 2));' },
            JSON = { "json", '{\n    "name": "love-gui",\n    "version": 1.5,\n    "active": true,\n    "tags": ["gui", "love2d"],\n    "license": null\n}' },
            XML = { "xml", '<?xml version="1.0"?>\n<!-- list -->\n<items total="2">\n    <item id="1">Caf&eacute;</item>\n    <item id="2"><![CDATA[a < b]]></item>\n</items>' },
            BBCode = { "bbcode", '[b]Bold[/b] and [i]italic[/i]\n[color=#ff8800]orange[/color] [url=https://love2d.org]link[/url]\n[img w=32 h=32]res://icon.png[/img]' },
            Markdown = { "markdown", "# Main Title\n## Subtitle\nText with **bold**, *italic*, ~~strikethrough~~ and `inline code`.\n> A blockquote example.- Unordered item- [x] Completed task- [ ] Pending task\n1. First item\n2. Second item\n[Example link](https://example.com)\n![Example image](https://example.com/image.png)\n<!-- HTML comment -->" },
        }
        local ORDER = { "Lua", "JavaScript", "JSON", "XML", "BBCode", "Markdown" }
        local code = GUI.CodeEditor.new({ language = "lua", rows = 10, layoutProps = AUTO })
        local langDD = c:add(GUI.Dropdown.new({ options = ORDER, selected = 1, layoutProps = { width = 140, height = "auto" } }))
        c:add(code)
        code:setText(SAMPLES.Lua[2], true)
        langDD:on("change", function(ev)
            local sample = SAMPLES[ev.item]
            code:setLanguage(sample[1])
            code:setText(sample[2], true)
            say("Language:" .. ev.item)
        end)

        c = card(p, "SpinBox and Slider", "Numeric values with limits and step, in horizontal or vertical orientation.")
        local r = row(c, 12)
        r:add(GUI.Label.new(autoW({ text = "Integer" })))
        r:add(GUI.SpinBox.new({ value = 10, min = 0, max = 50, step = 1, layoutProps = { width = 110, height = "auto" } }))
        r:add(GUI.Label.new(autoW({ text = "Decimal" })))
        r:add(GUI.SpinBox.new({ value = 1.5, min = 0, max = 5, step = 0.25, layoutProps = { width = 110, height = "auto" } }))
        local bar = GUI.ProgressBar.new({ max = 100, value = 40, lerp = true, layoutProps = AUTO })
        local sl = c:add(GUI.Slider.new({ min = 0, max = 100, step = 1, value = 40, layoutProps = AUTO }))
        sl:on("change", function(ev) bar:setValue(ev.value); say("Slider: " .. math.floor(ev.value)) end)
        c:add(GUI.Label.new({ text = "ProgressBar follows the slider (smoothed)", layoutProps = AUTO,
            style = { fg = "@textDisabled" } }))
        c:add(bar)
        c:add(GUI.Slider.new({ min = 0, max = 100, value = 70, enabled = false, layoutProps = AUTO }))

        c:add(GUI.Label.new({ text = "Vertical sliders (equalizer / mixer channels):", layoutProps = AUTO,
            style = { fg = "@textDisabled" } }))
        local eqRow = row(c, 16)
        local eqChannels = {
            { name = "Bass", val = 65 },
            { name = "Mid", val = 45 },
            { name = "Treble", val = 80 },
            { name = "Gain", val = 30 },
            { name = "Master", val = 75, disabled = true },
        }
        for _, ch in ipairs(eqChannels) do
            local col = GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } })
            col:setLayout("flex", { direction = "column", gap = 6, align = "center" })
            local channelRow = col:add(GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } }))
            channelRow:setLayout("flex", { direction = "row", gap = 4, align = "center" })
            local vsl = channelRow:add(GUI.Slider.new({
                orientation = "vertical",
                min = 0, max = 100, step = 1,
                value = ch.val,
                enabled = not ch.disabled,
                layoutProps = { width = 24, height = 110 }
            }))
            local vbar = channelRow:add(GUI.ProgressBar.new({
                orientation = "vertical",
                min = 0, max = 100,
                value = ch.val,
                lerp = true,
                layoutProps = { width = 14, height = 110 }
            }))
            local lblVal = col:add(GUI.Label.new({ text = tostring(ch.val), align = "center", layoutProps = { width = 42, height = "auto" } }))
            local lblName = col:add(GUI.Label.new({ text = ch.name, layoutProps = { width = "auto", height = "auto" }, style = { fg = "@textDisabled" } }))
            vsl:on("change", function(ev)
                vbar:setValue(ev.value)
                lblVal:setText(tostring(math.floor(ev.value)), false)
                say(ch.name .. " level: " .. math.floor(ev.value))
            end)
            eqRow:add(col)
        end

        c = card(p, "Dial", "Rotary knob: drag around its center, mouse wheel / arrows with focus, Home/End for the limits.")
        local dialRow = row(c, 20)
        local function dialCol(name, props)
            local col = GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } })
            col:setLayout("flex", { direction = "column", gap = 4, align = "center" })
            props.layoutProps = { width = props.size or 48, height = props.size or 48 }
            local dial = col:add(GUI.Dial.new(props))
            col:add(GUI.Label.new({ text = name, layoutProps = { width = "auto", height = "auto" },
                style = { fg = "@textDisabled" } }))
            dialRow:add(col)
            return dial
        end
        dialCol("Volume", { min = 0, max = 100, step = 1, value = 60, size = 72, showValue = true })
            :on("change", function(ev) say("Volume: " .. math.floor(ev.value)) end)
        dialCol("Pan", { min = -1, max = 1, step = 0.1, value = 0, showValue = true, size = 64,
            format = function(v) return v == 0 and "C" or string.format("%+.1f", v) end })
            :on("change", function(ev) say(string.format("Pan: %.1f", ev.value)) end)
        dialCol("Full circle", { min = 0, max = 360, step = 5, value = 90, sweep = 360, startAngle = -90 })
            :on("change", function(ev) say("Angle: " .. math.floor(ev.value) .. "°") end)
        dialCol("Disabled", { value = 0.7, enabled = false })

        c = card(p, "Stepper", "Wizard progress. Completed steps can be clicked to go back; Next/Back drive it from code.")
        local stepper = c:add(GUI.Stepper.new({ steps = { "Account", "Profile", "Plan", "Confirm" }, current = 2,
            layoutProps = AUTO }))
        local stepNav = row(c, 8)
        local back = stepNav:add(GUI.Button.new({ text = "Back", layoutProps = { width = 80, height = "auto" } }))
        local nextBtn = stepNav:add(GUI.Button.new({ text = "Next", layoutProps = { width = 80, height = "auto" } }))
        back:on("action", function() stepper:prev() end)
        nextBtn:on("action", function() stepper:next() end)
        stepper:on("change", function(ev)
            say("Step " .. ev.index .. ": " .. ev.item)
            back:setEnabled(not stepper:isFirst())
            nextBtn:setEnabled(not stepper:isLast())
        end)
        c:add(GUI.Label.new({ text = "With an error step and free navigation (clickable = \"all\"):", layoutProps = AUTO,
            style = { fg = "@textDisabled" } }))
        local free = c:add(GUI.Stepper.new({ clickable = "all", current = 3, layoutProps = AUTO,
            steps = { "Cart", { text = "Payment", error = true }, "Review", "Done" } }))
        free:on("change", function(ev) say("Free step: " .. ev.index) end)

        c = card(p, "Breadcrumb", "Click an earlier item to go back. Resize the window: the middle items collapse into \"...\".")
        local crumb = c:add(GUI.Breadcrumb.new({ items = { "Home", "Projects", "love-gui", "widgets", "examples", "showcase.lua" },
            layoutProps = AUTO }))
        crumb:on("select", function(ev)
            say("Go to: " .. ev.item)
            crumb:navigateTo(ev.index)
        end)
        local crumbBtn = c:add(GUI.Button.new({ text = "Reset path", layoutProps = { width = 110, height = "auto" } }))
        crumbBtn:on("action", function()
            crumb:setItems({ "Home", "Projects", "love-gui", "widgets", "examples", "showcase.lua" })
        end)
        c:add(GUI.Breadcrumb.new({ items = { "Settings", "Display" }, separator = ">", layoutProps = AUTO }))

        c = card(p, "Inspector", "Property grid: collapsible categories, filter box, typed editors, revert buttons for changed values. "
            .. "Drag the border between the columns, or drag a numeric label to scrub it (Shift = faster).")
        local crate = { name = "Crate", health = 80, speed = 3.5, mass = 12, solid = true, mode = "walk",
            tint = { 0.9, 0.6, 0.2 }, pos = { x = 4, y = 7 }, tags = { "wood", "loot" } }
        local insp = c:add(GUI.Inspector.new({ title = "Crate", subtitle = "demo object", layoutProps = { height = 360 } }))
        insp:setTarget(crate, {
            { key = "name", category = "Identity" },
            { key = "tags", type = "stringlist", category = "Identity", rows = 3 },
            { key = "health", type = "range", min = 0, max = 100, step = 1, default = 100, category = "Stats" },
            { key = "speed", type = "number", min = 0, max = 20, step = 0.1, default = 2, category = "Stats" },
            { key = "mass", type = "int", min = 1, max = 500, default = 10, category = "Stats" },
            { key = "solid", type = "bool", default = true, category = "Physics" },
            { key = "mode", type = "enum", options = { "idle", "walk", "run" }, default = "idle", category = "Physics",
                enabled = function(t) return t.solid end },
            { key = "tint", type = "color", default = { 1, 1, 1 }, category = "Appearance" },
            { key = "pos", type = "vec2", step = 0.5, category = "Transform" },
        })
        insp:on("change", function(ev)
            local function fmt(v) return type(v) == "table" and "{...}" or tostring(v) end
            say(string.format("%s: %s -> %s", ev.key, fmt(ev.oldValue), fmt(ev.value)))
        end)

        c = card(p, "Dropdown")
        local dd = c:add(GUI.Dropdown.new({ options = { "Português", "English", "Español", "日本語" }, selected = 1,
            layoutProps = AUTO }))
        dd:on("change", function(ev) say("Language:" .. ev.item) end)

        c = card(p, "ComboBox", "Editable field with a suggestion list: you can type a value outside the list.")
        local cb = c:add(GUI.ComboBox.new({ options = { "Red", "Green", "Blue", "Yellow" },
            placeholder = "Color...", layoutProps = AUTO }))
        cb:on("select", function(ev) say("Chosen color:" .. ev.item) end)
        cb:on("submit", function(ev) say("Typed color:" .. ev.text) end)
        addPage(p, "Inputs")
    end

    -- Page: Markdown -------------------------------------------------------------------------
    do
        local p = page("Markdown", "GUI.Markdown renders Markdown: headings, emphasis, lists, quotes, tables, links and highlighted code, with text selection.")
        local c = card(p, "Live preview", "Edit the source: the preview updates as you type. Click a link to see the \"link\" event.")
        local source = c:add(GUI.CodeEditor.new({ language = "markdown", rows = 10, layoutProps = AUTO }))
        local view = c:add(GUI.Markdown.new({ layoutProps = { height = 320 } }))
        source:setText("# Markdown\n\nSupports **bold**, *italic*, ~~strike~~ and `code`, plus [links](https://love2d.org).\n\n- [x] Lists and tasks\n  - nested\n- [x] Tables and text selection\n\n| Widget | Align | Notes |\n|:--|:-:|--:|\n| `Label` | center | static **text** |\n| `Markdown` | right | drag to select, Ctrl+C to copy |\n\n> Quotes with *emphasis*.\n\n```lua\nprint(\"highlighted\", 42)\n```", true)
        view:setText(source:getText())
        source:on("change", function() view:setText(source:getText()) end)
        view:on("link", function(ev) say("Link: " .. ev.url) end)
        addPage(p, "Markdown")
    end

    -- Page: RichText -------------------------------------------------------------------------
    do
        local p = page("RichText", "GUI.RichText renders rich formatted text with BBCode markup: inline icons, colors, links, quotes, headings and lists.")

        local cLive = card(p, "Live Editor & Preview", "Type BBCode below to preview formatted output. Drag to select text, Ctrl+C to copy, or click links.")
        local source = cLive:add(GUI.CodeEditor.new({ rows = 10, language="bbcode", layoutProps = AUTO }))
        local view = cLive:add(GUI.RichText.new({ layoutProps = { height = 280 } }))

        local demoText = "[h1][icon]star[/icon] BBCode RichText Showcase [icon]star[/icon][/h1]\n\n"
            .. "[b]Inline Icons:[/b] [icon]heart[/icon] [icon]accept_button[/icon] [icon]help[/icon] [icon]cog[/icon] and food: [icon]food:Apple[/icon] [icon]food:Cookie[/icon] [icon]food:Beer[/icon]\n"
            .. "Icons with custom size: [icon size=24]star[/icon] [icon size=24]food:Apple[/icon] [icon size=24]heart[/icon]\n\n"
            .. "[b]Text Formatting:[/b] [b]Bold[/b], [i]Italic[/i], [u]Underline[/u], [s]Strikethrough[/s] and [code]inline_code()[/code].\n\n"
            .. "[b]Colors & Highlight:[/b] [color=red]Red[/color], [color=green]Green[/color], [color=#3584e4]Blue[/color], [bg=#ffff00][color=black]Yellow highlight[/color][/bg].\n\n"
            .. "[b]Interactive Links:[/b] [url=https://love2d.org]Visit LÖVE2D[/url].\n\n"
            .. "[quote=Tip]Click on links or select text to copy with Ctrl+C![/quote]\n\n"
            .. "[list]\n[*]Item with icon [icon]accept_button[/icon] Done\n[*]Item with [b]bold[/b] text\n[*]Item with [color=orange]orange color[/color]\n[/list]"

        source:setText(demoText, true)
        view:setText(source:getText())
        source:on("change", function() view:setText(source:getText()) end)
        view:on("link", function(ev) say("RichText Link: " .. ev.url) end)

        -- Tutorial Card
        local cGuide = card(p, "BBCode Tag Reference & Tutorial", "Complete reference of supported tags in GUI.RichText.")
        local guideView = cGuide:add(GUI.RichText.new({ layoutProps = { height = 300 } }))
        local guideText = "[h2]How to use [icon][/h2]\n"
            .. "Icons are loaded from the built-in icon atlas ([code]Icons[/code]). You can use them in multiple ways:\n"
            .. "[list]\n"
            .. "[*][code][icon]heart[/icon][/code] - Displays the named icon (e.g. [icon]heart[/icon])\n"
            .. "[*][code][icon=star][/code] - Shorthand format (e.g. [icon=star])\n"
            .. "[*][code][icon size=24]food:Apple[/icon][/code] - Custom pixel size (e.g. [icon size=24]food:Apple[/icon])\n"
            .. "[*][code][color=red][icon]heart[/icon][/color][/code] - Tint icon with text color\n"
            .. "[/list]\n\n"
            .. "[b]Available sets:[/b] Farm-Fresh ([code]fatcow[/code], default) with thousands of utility icons ([code]heart[/code], [code]star[/code], [code]accept_button[/code], [code]cog[/code], [code]cross[/code], [code]disk[/code], etc.) and [code]food[/code] ([code]food:Apple[/code], [code]food:Cookie[/code], [code]food:Beer[/code], etc.).\n\n"
            .. "[hr]\n\n"
            .. "[h2]Other Supported Tags[/h2]\n"
            .. "[list]\n"
            .. "[*][code][b]..[/b][/code], [code][i]..[/i][/code], [code][u]..[/u][/code], [code][s]..[/s][/code]: Bold, italic, underline, strikethrough\n"
            .. "[*][code][color=#rgb|name]..[/color][/code]: Hex (#f00, #ff0000) or named (red, green, blue, cyan...)\n"
            .. "[*][code][bg=#rgb|name]..[/bg][/code]: Background highlight behind text\n"
            .. "[*][code][size=18]..[/size][/code]: Font size in pixels, relative (+2, -2) or em (1.2em)\n"
            .. "[*][code][url=https://...]Text[/url][/code]: Clickable link (emits [code]\"link\"[/code] event)\n"
            .. "[*][code][code]..[/code][/code]: Monospace code block or inline code with background\n"
            .. "[*][code][quote=Author]..[/quote][/code]: Quote block with vertical bar and indent\n"
            .. "[*][code][list] [*]Item 1 [*]Item 2 [/list][/code]: Bullet or numbered lists\n"
            .. "[*][code][h1]..[/h1][/code] to [code][h6]..[/h6][/code]: Scaled headings\n"
            .. "[*][code][align=center|right|left]..[/align][/code] or [code][center]..[/center][/code]\n"
            .. "[*][code][hr][/code]: Horizontal divider rule\n"
            .. "[*][code][br][/code]: Explicit line break\n"
            .. "[*][code][[[/code] -> [ : Literal bracket (escape with [[ to render [)\n"
            .. "[/list]"
        guideView:setText(guideText)

        addPage(p, "RichText")
    end

    -- Page: Lists and data -------------------------------------------------------------------
    do
        local p = page("Lists and data", "Fixed-height row widgets with virtualization: only the visible rows are drawn.")

        local c = card(p, "List", "Multiple selection (Ctrl/Shift/Ctrl+A); drag items to reorder. Double-click or Enter activates.")
        local items = {}
        for i = 1, 100000 do items[i] = "Item " .. i end
        items[3] = { text = "Item 3 (disabled)", enabled = false }
        local list = c:add(GUI.List.new({ items = items, multiple = true, layoutProps = { height = 150 } }))
        list:on("change", function(ev) say(#ev.indices .. " items selected") end)
        list:on("activate", function(ev) say("Activated:" .. tostring(list:getItem(ev.index))) end)
        list:on("rowmove", function(ev) say("List item moved: " .. ev.from .. " → " .. ev.to) end)

        c = card(p, "Tree", "Right/left arrows expand/collapse; drag to reorder or nest nodes; selection is per node.")
        local tree = c:add(GUI.Tree.new({ layoutProps = { height = 160 }, nodes = {
            { text = "love-gui", expanded = true, children = {
                { text = "core", expanded = true, children = { { text = "element.lua" }, { text = "input.lua" } } },
                { text = "widgets", children = { { text = "list.lua" }, { text = "tree.lua" }, { text = "table.lua" } } },
                { text = "themes", children = { { text = "dark.lua" }, { text = "light.lua" } } },
            } },
            { text = "main.lua" },
        } }))
        tree:on("change", function() local n = tree:getSelectedNode(); if n then say("Node:" .. n.text) end end)
        tree:on("nodemove", function(ev) say("Tree moved: " .. tostring(ev.node.text) .. " (row " .. tostring(ev.from) .. " → " .. tostring(ev.to) .. ")") end)

        c = card(p, "Table", "Click the header to sort (50 thousand rows).")
        local rows, cities = {}, { "Rio", "Lima", "Oslo", "Kyoto" }
        for i = 1, 50000 do rows[i] = { name = "Person" .. i, age = 18 + (i * 7) % 50, city = cities[i % 4 + 1] } end
        c:add(GUI.Table.new({
            layoutProps = { height = 180 },
            columns = {
                { title = "Name", key = "name", width = 160, sortable = true },
                { title = "Age", key = "age", width = 80, align = "right", sortable = true },
                { title = "City", key = "city", sortable = true },
            },
            rows = rows,
        }))

        c = card(p, "ListView", "Scrolling of arbitrary widgets.")
        local lv = c:add(GUI.ListView.new({ layoutProps = { height = 130 } }))
        for i = 1, 12 do lv:addItem(GUI.Checkbox.new({ text = "Scrollable option" .. i, h = 22 })) end
        addPage(p, "Lists and data")
    end

    -- Page: Menus and notices ----------------------------------------------------------------
    do
        local p = page("Menus and notices", "Popups, notifications and tab organization.")

        local c = card(p, "Menu", "Submenus, shortcuts, checked and disabled items. Also opens with a right click in this area.")
        local function openMenu(x, y)
            GUI.Menu.show(gui, {
                { text = "New", shortcut = "Ctrl+N", action = function() say("Menu: New") end },
                { text = "Open recent", items = {
                    { text = "project.lua", action = function() say("Menu: project.lua") end },
                    { text = "notes.txt", action = function() say("Menu: notes.txt") end },
                } },
                { separator = true },
                { text = "Compact mode", checked = true },
                { text = "Disabled", enabled = false },
            }, x, y)
        end
        local mb = c:add(GUI.Button.new(autoW({ text = "Open menu" })))
        mb:on("action", function() local bx, by = mb:getGlobalPosition(); openMenu(bx, by + mb.h) end)
        c:on("contextmenu", function(ev) openMenu(ev.x, ev.y) end)

        c = card(p, "RadialMenu (Pie Menu)", "Circular pie menu for quick selection with mouse, keyboard (arrows / 1..N) or gamepad stick.")
        local function openRadial(x, y)
            GUI.RadialMenu.show(gui, {
                { id = "sword", text = "Sword", icon = "food:Apple", action = function(it) say("Radial: " .. it.text) end },
                { id = "shield", text = "Shield", icon = "food:Fish", action = function(it) say("Radial: " .. it.text) end },
                { id = "potion", text = "Potion", icon = "food:Bread", action = function(it) say("Radial: " .. it.text) end },
                { id = "bow", text = "Bow", icon = "food:Mushroom", action = function(it) say("Radial: " .. it.text) end },
                { id = "magic", text = "Magic", icon = "food:Egg", action = function(it) say("Radial: " .. it.text) end },
            }, x, y, { centerText = "Item" })
        end
        local rb = c:add(GUI.Button.new(autoW({ text = "Open Radial Menu", icon = "food:Apple" })))
        rb:on("action", function()
            local bx, by = rb:getGlobalPosition()
            openRadial(bx + rb.w / 2, by + rb.h / 2)
        end)

        c = card(p, "Toast", "Temporary notifications; they disappear on their own or on click, and pause under the cursor.")
        local r = row(c)
        for _, kind in ipairs({ "info", "success", "warning", "error" }) do
            local tb = r:add(GUI.Button.new(autoW({ text = kind })))
            tb:on("action", function() GUI.Toast.show(gui, "Notice of type" .. kind, { kind = kind }) end)
        end
        local pos = r:add(GUI.Button.new(autoW({ text = "top" })))
        pos:on("action", function() GUI.Toast.show(gui, "Toast at the top", { position = "top" }) end)

        c = card(p, "Tabs", "Each tab has independent content.")
        local tabs = c:add(GUI.Tabs.new({ layoutProps = { height = 130 } }))
        local t1 = tabs:addTab("General", GUI.Container.new({ transparent = true }))
        t1:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        t1:add(GUI.Checkbox.new({ text = "General tab option", layoutProps = AUTO }))
        t1:add(GUI.Button.new({ text = "Button", layoutProps = AUTO }))
        local t2 = tabs:addTab("Advanced", GUI.Container.new({ transparent = true }))
        t2:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        t2:add(GUI.Toggle.new({ text = "Experimental mode", layoutProps = AUTO }))
        tabs:addTab("About", GUI.Label.new({ text = "  love-gui", x = 0, y = 0, w = 200, h = 24 }))
        tabs:addTab("Disabled", GUI.Container.new({ transparent = true }))
        tabs:setTabEnabled(4, false)
        tabs:on("change", function(ev) say("Tab:" .. tostring(ev.index or tabs:getSelected())) end)

        c = card(p, "Carousel", "Drag the cards sideways, use the dots or wait: it advances by itself every 3 s (pauses while the mouse is over it).")
        local show = c:add(GUI.Carousel.new({ autoplay = true, interval = 3, arrows = true, layoutProps = { height = 160 } }))
        local slideColors = { { 0.8, 0.3, 0.3 }, { 0.3, 0.6, 0.35 }, { 0.3, 0.45, 0.8 }, { 0.75, 0.6, 0.2 } }
        for i, col in ipairs(slideColors) do
            local s = show:addSlide(GUI.Container.new({ style = { bg = col, borderWidth = 0 } }))
            s:setLayout("flex", { direction = "column", gap = 6, padding = 12, align = "center", justify = "center" })
            s:add(GUI.Label.new({ text = "Slide " .. i, layoutProps = AUTO, style = { fg = { 1, 1, 1 } } }))
            if i == 2 then
                s:add(GUI.Button.new({ text = "Button on the slide", layoutProps = AUTO }))
            end
        end
        show:on("change", function(ev) say("Slide: " .. ev.index) end)

        c = card(p, "Accordion", "Collapsible sections: opening one closes the others (use multiple = true to keep several open). With a single section it becomes a collapsible. Keyboard: ↑/↓, Enter/Space.")
        local acc = c:add(GUI.Accordion.new({ layoutProps = AUTO }))
        local general = acc:addSection("General", GUI.Container.new({ transparent = true }), { open = true })
        general:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        general:add(GUI.Checkbox.new({ text = "Start with the system", layoutProps = AUTO }))
        general:add(GUI.Toggle.new({ text = "Notifications", layoutProps = AUTO }))
        local look = acc:addSection("Appearance", GUI.Container.new({ transparent = true }))
        look:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        look:add(GUI.Label.new({ text = "Brightness", layoutProps = AUTO }))
        look:add(GUI.Slider.new({ value = 0.6, layoutProps = AUTO }))
        acc:addSection("About", GUI.Label.new({ text = "  love-gui", h = 24 }))
        acc:addSection("Locked", GUI.Container.new({ transparent = true, h = 20 }), { enabled = false })
        acc:on("toggle", function(ev) say("Section" .. ev.index .. (ev.open and " open" or " closed")) end)

        local single = c:add(GUI.Accordion.new({ layoutProps = AUTO }))
        local more = single:addSection("More details (collapsible)", GUI.Container.new({ transparent = true }))
        more:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        more:add(GUI.Label.new({ text = "Content that appears and disappears.", layoutProps = AUTO }))

        c = card(p, "Closable tabs", "closable = true puts a × on each tab (or the middle button). The tabclose event can be canceled; the \"Pinned\" tab has no button.")
        local closable = c:add(GUI.Tabs.new({ closable = true, layoutProps = { height = 110 } }))
        local docCount = 0
        local function newDoc()
            docCount = docCount + 1
            local body = closable:addTab("Document" .. docCount, GUI.Container.new({ transparent = true }))
            body:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            body:add(GUI.Label.new({ text = "Document content" .. docCount, layoutProps = AUTO }))
            closable:select(#closable.tabs)
        end
        newDoc(); newDoc(); newDoc()
        closable:addTab("Pinned", GUI.Label.new({ text = "  This tab cannot be closed.", x = 0, y = 0, w = 240, h = 24 }))
        closable:setTabClosable(#closable.tabs, false)
        closable:on("tabclose", function(ev) say("Closing tab" .. ev.index) end)
        local newBtn = c:add(GUI.Button.new({ text = "New tab", icon = "add", layoutProps = AUTO }))
        newBtn:on("action", newDoc)

        c = card(p, "Tabs with many tabs","When they do not fit, the header gets arrows and scrolls with the mouse wheel; the selected tab is scrolled into view.")
        local many = c:add(GUI.Tabs.new({ layoutProps = { height = 110 } }))
        local names = { "File", "Edit", "View", "Insert", "Format", "Tools", "Window",
            "Help", "Project", "Debug", "Build", "Extensions", "Terminal", "Output" }
        for i, name in ipairs(names) do
            local body = many:addTab(name, GUI.Container.new({ transparent = true }))
            body:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            body:add(GUI.Label.new({ text = ("Content of tab %d of %d: %s"):format(i, #names, name), layoutProps = AUTO }))
        end
        local jump = c:add(GUI.Button.new({ text = "Go to the last tab", layoutProps = AUTO }))
        jump:on("action", function() many:select(#names) end)
        addPage(p, "Menus and notices")
    end

    -- Page: Layout ---------------------------------------------------------------------------
    do
        local p = page("Layout", "Flex, Grid, anchors and scrolling. Resize the window to see the containers rearrange.")

        local function tile(text, props)
            props = props or {}
            props.text = text
            props.align = "center"
            return GUI.Button.new(props)
        end

        local c = card(p, "Flex", "Fixed header, growing content (grow = 1) and footer.")
        local f = GUI.Container.new({ layoutProps = { height = 150 } })
        f:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        f:add(tile("Header", { layoutProps = { height = 28 } }))
        local mid = GUI.Container.new({ transparent = true, layoutProps = { grow = 1 } })
        mid:setLayout("flex", { direction = "row", gap = 6 })
        mid:add(tile("grow 1", { layoutProps = { grow = 1 } }))
        mid:add(tile("grow 2", { layoutProps = { grow = 2 } }))
        mid:add(tile("fixed 80", { layoutProps = { width = 80 } }))
        f:add(mid)
        f:add(tile("Footer", { layoutProps = { height = 28 } }))
        c:add(f)

        c = card(p, "Flex — justify", "start / center / end / between / around.")
        for _, j in ipairs({ "start", "center", "end", "between", "around" }) do
            local strip = GUI.Container.new({ transparent = true, layoutProps = { height = 26 } })
            strip:setLayout("flex", { direction = "row", gap = 6, justify = j })
            for i = 1, 3 do strip:add(tile(j .. " " .. i, { layoutProps = { width = 90 } })) end
            c:add(strip)
        end

        c = card(p, "Flex — wrap", "With wrap = true, items that do not fit wrap onto the next line."
            .. "Change the container width, the gap between rows and the alignContent.")
        local tags = GUI.Container.new({ layoutProps = { width = 420, height = 130 } })
        tags:setLayout("flex", { wrap = true, gap = 6, padding = 8, align = "start" })
        local tagWords = { "lua", "love2d", "layout", "flex", "wrap", "grid", "windows", "themes", "text", "tree", "table", "menu" }
        local function addTag()
            local n = #tags.children + 1
            local word = tagWords[(n - 1) % #tagWords + 1]
            tags:add(tile(word, { layoutProps = { width = 40 + #word * 8, height = 24 } }))
        end
        for _ = 1, 9 do addTag() end

        local wrapRow = row(c, 8)
        wrapRow:add(GUI.Label.new({ text = "width", layoutProps = { width = 70, height = "auto" } }))
        local wLabel = GUI.Label.new({ text = "420", layoutProps = { width = 36, height = "auto" } })
        local wSlider = wrapRow:add(GUI.Slider.new({ min = 100, max = 700, step = 10, value = 420,
            layoutProps = { grow = 1, height = "auto" } }))
        wrapRow:add(wLabel)
        wSlider:on("change", function(ev)
            local v = math.floor(ev.value + 0.5)
            wLabel:setText(tostring(v))
            tags:setLayoutProps({ width = v, height = 130 })
        end)

        local gapRow = row(c, 8)
        gapRow:add(GUI.Label.new({ text = "crossGap", layoutProps = { width = 70, height = "auto" } }))
        local gLabel = GUI.Label.new({ text = "6", layoutProps = { width = 36, height = "auto" } })
        local gSlider = gapRow:add(GUI.Slider.new({ min = 0, max = 30, step = 1, value = 6,
            layoutProps = { grow = 1, height = "auto" } }))
        gapRow:add(gLabel)
        gSlider:on("change", function(ev)
            local v = math.floor(ev.value + 0.5)
            gLabel:setText(tostring(v))
            tags.layoutEngine.crossGap = v
            tags:invalidateLayout()
        end)

        local optRow = row(c, 8)
        local acDD = optRow:add(GUI.Dropdown.new({ options = { "start", "center", "end", "stretch" }, selected = 1,
            layoutProps = { width = 120, height = "auto" } }))
        acDD:on("change", function(ev)
            tags.layoutEngine.alignContent = ev.item
            tags:invalidateLayout()
        end)
        optRow:add(GUI.Label.new({ text = "alignContent", layoutProps = { width = "auto", height = "auto" } }))
        local addBtn = optRow:add(GUI.Button.new({ text = "Add tag", layoutProps = { width = "auto", height = "auto" } }))
        addBtn:on("click", function() addTag(); say("Tags: " .. #tags.children) end)
        c:add(tags)

        c = card(p, "Grid", "Fixed and fr columns; cells span several columns (colSpan).")
        local g = GUI.Container.new({ layoutProps = { height = 150 } })
        g:setLayout("grid", { columns = { 90, "1fr", "1fr" }, rows = { "1fr", "1fr", "1fr" }, gap = 6, padding = 8 })
        for i = 1, 6 do g:add(tile("Cell" .. i)) end
        g:add(tile("colSpan 2", { layoutProps = { colSpan = 2 } }))
        c:add(g)

        c = card(p, "Anchors", "Fixed distance to the edges; with two opposite anchors the child stretches.")
        local a = GUI.Container.new({ layoutProps = { height = 110 } })
        a:setLayout("anchors", {})
        a:add(tile("left + right", { layoutProps = { height = 26, anchors = { left = 8, right = 8, top = 8 } } }))
        a:add(tile("bottom-right corner", { layoutProps = { width = 150, height = 26, anchors = { right = 8, bottom = 8 } } }))
        a:add(tile("bottom left", { layoutProps = { width = 130, height = 26, anchors = { left = 8, bottom = 8 } } }))
        c:add(a)

        c = card(p, "Box model", "Change the border, padding, gap and the margin of item B: the layout redoes itself instantly."
            .. "The colors show each layer (border, padding, content and margin).")
        local boxStage = BoxStage.new({ layoutProps = { height = 200 }, borderWidth = 4, padding = 12 })
        boxStage:setLayout("flex", { direction = "row", gap = 8 })
        boxStage:add(tile("A", { layoutProps = { grow = 1 } }))
        local itemB = boxStage:add(tile("B", { layoutProps = { grow = 1 }, margin = 10 }))
        boxStage:add(tile("C", { layoutProps = { grow = 1 } }))
        boxStage.itemB = itemB
        boxStage.readout = GUI.Label.new({ text = "", layoutProps = AUTO, style = { fg = "@textDisabled" } })

        local legend = row(c, 14)
        for _, e in ipairs({ { "border", BoxStage.colors.border }, { "padding", BoxStage.colors.padding },
                { "content", BoxStage.colors.content }, { "B margin", BoxStage.colors.margin } }) do
            legend:add(GUI.Label.new({ text = e[1], layoutProps = { width = "auto", height = "auto" },
                style = { fg = { e[2][1], e[2][2], e[2][3], 1 } } }))
        end
        c:add(boxStage)
        c:add(boxStage.readout)

        local resets = {}
        local function control(name, min, max, value, apply)
            local r = row(c, 8)
            r:add(GUI.Label.new({ text = name, layoutProps = { width = 130, height = "auto" } }))
            local valueLabel = GUI.Label.new({ text = "", layoutProps = { width = 36, height = "auto" } })
            local sl = r:add(GUI.Slider.new({ min = min, max = max, step = 1, value = value,
                layoutProps = { grow = 1, height = "auto" } }))
            r:add(valueLabel)
            sl:on("change", function(ev)
                local v = math.floor(ev.value + 0.5)
                valueLabel:setText(tostring(v))
                apply(v)
            end)
            valueLabel:setText(tostring(value))
            resets[#resets + 1] = function() sl:setValue(value) end
        end
        control("borderWidth", 0, 16, 4, function(v) boxStage:setBorderWidth(v) end)
        control("padding", 0, 40, 12, function(v) boxStage:setPadding(v) end)
        control("gap", 0, 30, 8, function(v) boxStage.layoutEngine.gap = v; boxStage:invalidateLayout() end)
        control("item B margin", 0, 30, 10, function(v) itemB:setMargin(v) end)

        local r = row(c, 8)
        local dirDD = r:add(GUI.Dropdown.new({ options = { "row", "column" }, selected = 1,
            layoutProps = { width = 120, height = "auto" } }))
        dirDD:on("change", function(ev)
            boxStage.layoutEngine.direction = ev.item
            boxStage:invalidateLayout()
        end)
        r:add(GUI.Label.new({ text = "Flex direction", layoutProps = { width = "auto", height = "auto" } }))
        local reset = r:add(GUI.Button.new({ text = "Reset", layoutProps = { width = "auto", height = "auto" } }))
        reset:on("click", function()
            for _, fn in ipairs(resets) do fn() end
            dirDD:setSelected(1, true)
            boxStage.layoutEngine.direction = "row"
            boxStage:invalidateLayout()
            say("Box model reset")
        end)

        c = card(p, "Overflow", "Content is not squeezed: the container gets scrollbars.")
        local o = GUI.Container.new({ overflow = "auto", layoutProps = { height = 120 } })
        o:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
        for i = 1, 8 do o:add(tile("Row" .. i .. " (fixed width 420)", { layoutProps = { width = 420, height = 24 } })) end
        c:add(o)
        addPage(p, "Layout")
    end

    -- Page: Images ---------------------------------------------------------------------------
    do
        local p = page("Images", "Image widget: fit modes, alignment, atlas regions, filter and tint.")
        local test, atlas = Samples.test(), Samples.atlas()
        local ok, logo = pcall(love.graphics.newImage, "love-gui/examples/love2dlogo.png")

        -- Labeled column: the image inside a fixed box (the border shows the widget's limits).
        -- Returns the Image widget.
        local function sample(parent, label, props, w, h)
            local col = GUI.Container.new({ transparent = true, layoutProps = { width = w + 4, height = "auto" } })
            col:setLayout("flex", { direction = "column", gap = 4, align = "center" })
            local frame = GUI.Container.new({ layoutProps = { width = w + 4, height = h + 4 } })
            frame:setLayout("anchors", {})
            props.layoutProps = { anchors = { left = 2, right = 2, top = 2, bottom = 2 } }
            local img = frame:add(GUI.Image.new(props))
            col:add(frame)
            col:add(GUI.Label.new({ text = label, align = "center", layoutProps = { width = "auto", height = "auto" },
                style = { fg = "@textDisabled" } }))
            parent:add(col)
            return img
        end
        local function samples(parent, gap)
            local r = GUI.Container.new({ transparent = true, layoutProps = AUTO })
            r:setLayout("flex", { direction = "row", gap = gap, align = "start" })
            parent:add(r)
            return r
        end

        local c = card(p, "fit", "The same 160×80 image in a 110×110 box. The colored corner marks show what gets cropped.")
        local r = samples(c, 10)
        for _, fit in ipairs({ "stretch", "contain", "cover", "none" }) do
            sample(r, fit, { image = test, fit = fit }, 110, 110)
        end

        c = card(p, "align", "In contain the image touches one edge; in cover it chooses which part of the crop remains.")
        r = samples(c, 10)
        for _, a in ipairs({ "start", "center", "end" }) do
            sample(r, "contain / " .. a, { image = test, fit = "contain", align = a }, 110, 110)
        end
        for _, a in ipairs({ "start", "end" }) do
            sample(r, "cover / " .. a, { image = test, fit = "cover", align = a }, 110, 110)
        end

        c = card(p, "filter", "8×8 pixel art enlarged 12×: nearest preserves the pixels, linear blurs them.")
        r = samples(c, 16)
        sample(r, "linear", { image = Samples.sprite() }, 96, 96)
        sample(r, "nearest", { image = Samples.sprite(), filter = "nearest" }, 96, 96)
        sample(r, "nearest, 1:1", { image = Samples.sprite(), filter = "nearest", fit = "none" }, 96, 96)

        c = card(p, "region", "Each icon of the 64×16 atlas is a 16×16 region, enlarged 4×.")
        r = samples(c, 12)
        atlas:setFilter("nearest", "nearest")
        for i, name in ipairs({ "circle", "diamond", "square", "triangle" }) do
            sample(r, name, { image = atlas, region = { (i - 1) * 16, 0, 16, 16 } }, 64, 64)
        end
        sample(r, "whole atlas", { image = atlas, fit = "contain" }, 128, 64)

        c = card(p, "tint and opacity", "tint multiplies the image color; the element opacity comes from the slider.")
        r = samples(c, 12)
        local images = {}
        local tints = { { nil, "original" }, { { 1, 0.5, 0.5 }, "red" }, { { 0.5, 1, 0.6 }, "green" },
            { { 0.6, 0.7, 1 }, "blue" }, { { 0.4, 0.4, 0.4 }, "darkened" } }
        for _, t in ipairs(tints) do
            images[#images + 1] = sample(r, t[2], { image = ok and logo or test, fit = "contain", tint = t[1] }, 80, 80)
        end
        local sl = c:add(GUI.Slider.new({ min = 0, max = 1, step = 0.05, value = 1, layoutProps = AUTO }))
        sl:on("change", function(ev)
            for _, im in ipairs(images) do im.opacity = ev.value end
            say(("Opacity: %d%%"):format(ev.value * 100))
        end)

        c = card(p, "shader", "Shader applied only to the image (the previous one is restored). The amount and time uniforms are handled by the widget; the slider changes amount.")
        local shaded = {}
        local base = ok and logo or test
        r = samples(c, 10)
        sample(r, "no shader", { image = base, fit = "contain" }, 90, 90)
        local failed
        for _, name in ipairs(Shaders.names) do
            local sh, err = Shaders.get(name)
            if sh then
                local uniforms = { amount = 1 }
                shaded[#shaded + 1] = { img = sample(r, name, { image = base, fit = "contain", shader = sh,
                    uniforms = uniforms }, 90, 90), uniforms = uniforms }
            else
                failed = (failed and failed .. "; " or "") .. name .. ": " .. tostring(err)
            end
        end
        if failed then
            c:add(GUI.Label.new({ text = "Failed to compile:" .. failed, wrap = true, layoutProps = AUTO,
                style = { fg = "@accent" } }))
        end
        local row2 = row(c, 10)
        row2:add(GUI.Label.new(autoW({ text = "amount" })))
        local amt = row2:add(GUI.Slider.new({ min = 0, max = 1, step = 0.01, value = 1, layoutProps = { grow = 1, height = "auto" } }))
        amt:on("change", function(ev)
            for _, s in ipairs(shaded) do s.uniforms.amount = ev.value end
            say(("Shader amount: %.2f"):format(ev.value))
        end)

        c = card(p, "shader + region + cover", "The shader also works with atlas regions and crops; here the atlas with a ripple and the image with cover and mosaic.")
        r = samples(c, 12)
        local wave, pix = Shaders.get("wave"), Shaders.get("pixelate")
        sample(r, "region + wave", { image = atlas, region = { 0, 0, 16, 16 }, shader = wave, uniforms = { amount = 1 } }, 80, 80)
        sample(r, "atlas + pulse", { image = atlas, fit = "contain", shader = Shaders.get("pulse"), uniforms = { amount = 1 } }, 128, 64)
        sample(r, "cover + pixelate", { image = test, fit = "cover", shader = pix, uniforms = { amount = 0.9 } }, 110, 80)
        sample(r, "tint + sepia", { image = base, fit = "contain", tint = { 1, 0.9, 0.8 }, shader = Shaders.get("sepia"),
            uniforms = { amount = 1 } }, 80, 80)

        c = card(p, "Canvas (Drawing Surface)", "Interactive drawing viewport with pan (drag middle/space), zoom (wheel) and checkerboard.")
        local canvasBox = c:add(GUI.Container.new({ layoutProps = { height = 140 } }))
        canvasBox:setLayout("anchors", {})
        local cnv = canvasBox:add(GUI.Canvas.new({
            layoutProps = { anchors = { left = 0, right = 0, top = 0, bottom = 0 } },
            checkerboard = true,
            checkerSize = 10,
            zoomable = true,
            pannable = true,
            onDraw = function(self, r, w, h)
                r:rect(20, 20, 70, 70, { 0.25, 0.46, 0.85, 0.85 }, 6)
                r:circle(150, 55, 30, { 0.95, 0.35, 0.35, 0.85 })
                r:line({ 20, 110, 60, 95, 100, 125, 140, 100, 180, 120 }, { 0.35, 0.8, 0.45, 1 }, 3)
                r:print("Canvas: Scroll to zoom, middle click to pan", 24, 25, { 1, 1, 1, 1 })
            end
        }))
        cnv:on("canvaszoom", function(ev) say(("Canvas zoom: %.2fx"):format(ev.zoom)) end)
        addPage(p, "Images")
    end

    -- Page: Touch controls -------------------------------------------------------------------
    do
        local p = page("Touch controls", "On-screen controls for mobile games. Each finger drives its own control, so on a touch screen you can "
            .. "use several at once; with a mouse you can try them one at a time.")
        local c = card(p, "Game stage", "Left stick moves the player (speed from the slider), the dark area looks around and a tap shoots, "
            .. "A hops, B and X make rings, Y has a 5 s cooldown, and holding Items opens a wheel: drag to a color and lift.")

        local stage = c:add(TouchStage.new({ layoutProps = { height = 380 } }))
        local controls = stage:add(GUI.TouchControls.new({ margin = 20 }))

        -- the look pad goes first so it sits under everything else and the gaps fall through to it
        local pad = controls:add(GUI.TouchPad.new({ showArea = true, sensitivity = 0.01, inertia = 6,
            layoutProps = { anchors = { left = 0, top = 0, right = 0, bottom = 0 } } }))
        local stick = controls:place(GUI.Joystick.new({ radius = 60, deadzone = 0.12 }), "bottomleft")
        -- Each button has a letter and an icon (the icon wins while it is set; the "Icons" option below toggles them).
        local ICONS = { jump = "flat-icons-large:chevrons_up", ring = "flat-icons-large:target",
            dash = "flat-icons-large:dash", skill = "flat-icons-large:fire" }
        local face = controls:place(GUI.ButtonCluster.new({ size = 170, buttons = {
            { id = "jump", text = "A", icon = ICONS.jump }, { id = "ring", text = "B", icon = ICONS.ring },
            { id = "dash", text = "X", icon = ICONS.dash }, { id = "skill", text = "Y", icon = ICONS.skill, cooldown = 5 } } }), "bottomright")
        local wheel = controls:place(GUI.RadialButton.new({ text = "Items", size = 64,
            radial = { startAngle = -135, outerRadius = 100 },
            items = {
                { id = "red", text = "Red", color = { 0.75, 0.25, 0.25, 0.95 } },
                { id = "green", text = "Green", color = { 0.25, 0.65, 0.35, 0.95 } },
                { id = "blue", text = "Blue", color = { 0.25, 0.45, 0.85, 0.95 } },
                { id = "gold", text = "Gold", color = { 0.85, 0.65, 0.2, 0.95 } },
            } }), "topleft")
        local throttle = controls:place(GUI.TouchSlider.new({ length = 150, value = 0.5 }), "topright")

        stage.stick, stage.throttle = stick, throttle
        local info = row(c, 16)
        local function infoLabel(width)
            return info:add(GUI.Label.new({ text = " ", layoutProps = { width = width, height = 20 }, style = { fg = "@textDisabled" } }))
        end
        stage.readout = { stick = infoLabel(150), speed = infoLabel(130), aim = infoLabel(90) }

        local COLORS = { red = { 0.9, 0.35, 0.35 }, green = { 0.35, 0.8, 0.45 }, blue = { 0.35, 0.65, 1 }, gold = { 0.95, 0.75, 0.25 } }
        pad:on("look", function(ev) stage.aim = stage.aim + ev.dx end)
        pad:on("tap", function() stage:burst("shot", { 1, 0.9, 0.5 }); say("Look pad: tap (shoot)") end)
        face:on("press", function(ev)
            local id = ev.item.id
            if id == "jump" then stage.hop = 1
            elseif id == "ring" then stage:burst("ring", { 1, 0.6, 0.3 })
            elseif id == "dash" then stage:burst("ring", { 0.4, 0.9, 1 })
            else stage:burst("shot", { 1, 0.4, 0.9 }); stage:burst("ring", { 1, 0.4, 0.9 }) end
            say("Button " .. ev.item.text .. " pressed")
        end)
        face:on("blocked", function(ev) say("Button " .. ev.item.text .. " is cooling down") end)
        face:on("ready", function(ev) say("Button " .. ev.item.text .. " is ready") end)
        wheel:on("select", function(ev)
            stage.color = COLORS[ev.item.id]
            say("Wheel: " .. ev.item.text)
        end)
        wheel:on("cancel", function() say("Wheel: nothing chosen") end)
        throttle:on("change", function(ev) say(("Throttle: %d%%"):format(ev.value * 100 + 0.5)) end)

        c = card(p, "Overlay options", "GUI.TouchControls anchors the controls to the corners, keeps them inside the safe area and fades or hides them all at once.")
        local opts = row(c, 14)
        local floating = opts:add(GUI.Checkbox.new(autoW({ text = "Floating stick (left side)" })))
        floating:on("change", function(ev)
            stick:cancel()
            if ev.value then
                stick.mode = "floating"
                stick.layoutProps.anchors = { left = 0, top = 0, bottom = 0 }
                stick:setSize(280, 120)
            else
                stick.mode = "fixed"
                stick.layoutProps.anchors = { left = 20, bottom = 20 }
                stick:setSize(120, 120)
            end
            controls:invalidateLayout()
            say(ev.value and "Joystick: floating" or "Joystick: fixed")
        end)
        local dynamic = opts:add(GUI.Checkbox.new(autoW({ text = "Dynamic stick (follows the finger)" })))
        dynamic:on("change", function(ev)
            stick.follow = ev.value
            say(ev.value and "Joystick: dynamic (the base follows the finger)" or "Joystick: static base")
        end)
        local useIcons = opts:add(GUI.Checkbox.new(autoW({ text = "Icons", checked = true })))
        useIcons:on("change", function(ev)
            for id, icon in pairs(ICONS) do face:getButton(id).icon = ev.value and icon or nil end
            say(ev.value and "Buttons: icons" or "Buttons: letters")
        end)
        local shown = opts:add(GUI.Checkbox.new(autoW({ text = "Controls visible", checked = true })))
        shown:on("change", function(ev)
            if ev.value then controls:show() else controls:hide() end
        end)
        opts:add(GUI.Label.new(autoW({ text = "Opacity" })))
        local op = opts:add(GUI.Slider.new({ min = 0.2, max = 1, value = 1, layoutProps = { width = 140, height = 20 } }))
        op:on("change", function(ev) controls:setOpacity(ev.value) end)

        c = card(p, "D-pad, steering wheel and aimed ability", "DPad: slide the finger, 8 directions. SteeringWheel: turn it with a finger, "
            .. "it springs back. AimButton: press, drag to aim and lift to cast (a tap casts without aiming; 3 s cooldown).")
        -- a dark panel whatever the theme: the controls are neutral translucent white, made to sit over a game scene
        local rack = c:add(GUI.Container.new({ layoutProps = { height = 260 },
            style = { bg = { 0.1, 0.14, 0.12, 1 }, borderColor = { 0.3, 0.34, 0.32, 1 } } }))
        local rc = rack:add(GUI.TouchControls.new({ margin = 20 }))
        local dpad = rc:place(GUI.DPad.new({ directions = 8, size = 130 }), "bottomleft")
        local steer = rc:place(GUI.SteeringWheel.new({ size = 150, maxAngle = 120 }), "bottomleft", 230, 20)
        local aimBtn = rc:place(GUI.AimButton.new({ text = "Fire", icon = "flat-icons-large:crosshair", size = 64, cooldown = 3,
            aimRadius = 90 }), "bottomright", 110, 70)

        local info2 = row(c, 16)
        local function infoLabel2(text, width)
            return info2:add(GUI.Label.new({ text = text, layoutProps = { width = width, height = 20 }, style = { fg = "@textDisabled" } }))
        end
        local dl, wl, al = infoLabel2("d-pad: neutral", 150), infoLabel2("wheel: +0°", 130), infoLabel2("aim: -", 300)
        -- The labels are written with `.text` (no relayout) and from few distinct strings: a changing string per
        -- frame would flood the renderer's text cache.
        dpad:on("change", function(ev) dl.text = "d-pad: " .. (ev.dir or "neutral") end)
        steer:on("change", function(ev) wl.text = string.format("wheel: %+d°", math.floor(ev.angle / 5 + 0.5) * 5) end)
        aimBtn:on("aim", function(ev)
            al.text = ev.aimed and string.format("aim: %d° · power %d%%", math.floor(math.deg(ev.angle) / 5 + 0.5) * 5,
                math.floor(ev.magnitude * 10 + 0.5) * 10) or "aim: -"
        end)
        aimBtn:on("cast", function(ev)
            al.text = ev.aimed and "cast: aimed" or "cast: tap (no aim)"
            say(ev.aimed and "Ability cast with aim" or "Ability cast without aim")
        end)
        aimBtn:on("cancel", function() al.text = "aim: cancelled" end)

        addPage(p, "Touch controls")
    end

    -- Page: Icons ----------------------------------------------------------------------------
    do
        local p = page("Icons", "Icons by name: icon = \"folder\" (FatCow, 16×16), \"food:Apple\", or the flat Kenney sets \"flat-icons-large:fire\" (96 px) "
            .. "and \"flat-icons:fire\" (48 px). Any of them can be drawn at another size with iconSize. Credits: Farm-Fresh Web Icons (CC BY 3.0), "
            .. "Pixel Food (CC0) and Kenney's Mobile Controls (CC0).")

        local c = card(p, "Browser", "Type to filter the icons (virtualized list): FatCow, food: and the two flat sets (flat-icons-large:, flat-icons:). "
            .. "Select one to see it enlarged and copy the name with Ctrl+C in the field.")
        local all = {}
        for name in pairs(GUI.Icons.getSet("fatcow").icons) do all[#all + 1] = name end
        table.sort(all)
        for name in pairs(GUI.Icons.getSet("food").icons) do all[#all + 1] = "food:" .. name end
        -- the flat icons are white, so they show up on the dark preview below (not in the themed list rows)
        local flatNames = {}
        for name in pairs(GUI.Icons.getSet("flat-icons-large").icons) do flatNames[#flatNames + 1] = name end
        table.sort(flatNames)
        for _, set in ipairs({ "flat-icons-large", "flat-icons" }) do
            for _, name in ipairs(flatNames) do all[#all + 1] = set .. ":" .. name end
        end
        local shown = all
        local search = c:add(GUI.TextInput.new({ placeholder = "Filter (e.g. folder, arrow, food:, flat-icons-large:)", layoutProps = AUTO }))
        local list = GUI.List.new({ items = all, layoutProps = { height = 200 },
            getIcon = function(item) return item end,
            -- the flat icons are white: tint them with the row's text color so they show on the themed rows
            getIconColor = function(item, fg)
                if item:find("^flat%-icons") then return fg end
            end })
        c:add(list)
        local preview = GUI.Container.new({ layoutProps = AUTO, style = { bg = { 0.13, 0.15, 0.18, 1 } } })
        preview:setLayout("flex", { direction = "row", padding = 10, align = "center" })
        local big = preview:add(GUI.Label.new({ text = "(none selected)", icon = "folder", iconSize = 64, layoutProps = AUTO,
            style = { fg = { 1, 1, 1, 1 } } }))
        c:add(preview)
        search:on("change", function(ev)
            local q, out = ev.text:lower(), {}
            for _, name in ipairs(all) do
                if q == "" or name:lower():find(q, 1, true) then out[#out + 1] = name end
            end
            shown = out
            list:setItems(out)
            say(#out .. " icons")
        end)
        list:on("change", function(ev)
            local name = shown[ev.indices[1]]
            if name then
                big:setIcon(name)
                big:setText(name)
                say("Icon:" .. name)
            end
        end)

        c = card(p, "Flat icons (Kenney)", "The 42 icons of flat-icons-large (96 px) and flat-icons (48 px), the same names in both. They are white, made to be "
            .. "tinted and drawn at any size (iconSize). Click one to see its name.")
        local gallery = GUI.Container.new({ layoutProps = AUTO, style = { bg = { 0.13, 0.15, 0.18, 1 } } })
        gallery:setLayout("flex", { direction = "row", wrap = true, gap = 6, crossGap = 6, padding = 10 })
        for _, name in ipairs(flatNames) do
            local tile = GUI.Label.new({ icon = "flat-icons-large:" .. name, iconSize = 40, align = "center",
                layoutProps = { width = 52, height = 52 } })
            tile:on("click", function() say("flat-icons-large:" .. name) end)
            gallery:add(tile)
        end
        c:add(gallery)

        c = card(p, "Button", "icon, iconPosition (left/right) and iconSize. Without text it becomes an icon-only button; disabled dims the icon.")
        local r = row(c)
        r:add(GUI.Button.new(autoW({ text = "Open", icon = "folder" })))
        r:add(GUI.Button.new(autoW({ text = "Next", icon = "arrow_right", iconPosition = "right" })))
        r:add(GUI.Button.new(autoW({ text = "Apple", icon = "food:Apple", iconSize = 32 })))
        r:add(GUI.Button.new(autoW({ icon = "diskette" })))
        r:add(GUI.Button.new(autoW({ icon = "cross" })))
        r:add(GUI.Button.new(autoW({ text = "Disabled", icon = "lock", enabled = false })))

        c = card(p, "Label", "icon before the text (ignored with wrap or markup).")
        r = row(c, 16)
        r:add(GUI.Label.new(autoW({ text = "Warning", icon = "error" })))
        r:add(GUI.Label.new(autoW({ text = "Information", icon = "information" })))
        r:add(GUI.Label.new(autoW({ text = "Ready", icon = "accept_button" })))

        c = card(p, "Tabs", "addTab(title, content, index, icon) or setTabIcon(i, icon).")
        local tabs = c:add(GUI.Tabs.new({ layoutProps = { height = 90 } }))
        tabs:addTab("Files", nil, nil, "folder")
        tabs:addTab("Images", nil, nil, "picture")
        tabs:addTab("Music", nil, nil, "music")
        tabs:addTab("Locked", nil, nil, "lock")
        tabs:setTabEnabled(4, false)

        c = card(p, "List, Tree and Table", "List: item.icon or getIcon (click icons for callbacks); Tree: node.icon; Table: col.icon(row) and headerIcon.")
        r = row(c, 12)
        r.layoutProps = { height = 170 }
        local iconList = r:add(GUI.List.new({ layoutProps = { width = 130, height = 160 }, items = {
            { text = "Documents", icon = "folder" }, { text = "Images", icon = "picture" },
            { text = "Music", icon = "music" }, { text = "Videos", icon = "film" }, { text = "No icon" } } }))
        iconList:on("iconclick", function(ev)
            say("Clicked list icon '" .. tostring(ev.icon) .. "' on item " .. tostring(ev.index) .. " (" .. tostring(ev.item.text) .. ")")
        end)
        local iconTree = r:add(GUI.Tree.new({ layoutProps = { width = 170, height = 160 }, nodes = {
            { text = "project", icon = "folder", expanded = true, children = {
                { text = "main.lua", icon = "page_white_code" }, { text = "leia-me.txt", icon = "page_white_text" },
                { text = "assets", icon = "folder", children = { { text = "logo.png", icon = "picture" } } } } } } }))
        iconTree:on("iconclick", function(ev)
            say("Clicked tree icon '" .. tostring(ev.icon) .. "' on node '" .. tostring(ev.node.text) .. "'")
        end)
        r:add(GUI.Table.new({ layoutProps = { width = 260, height = 160 },
            columns = {
                { title = "Item", key = "name", width = 140, headerIcon = "tag",
                    icon = function(row) return row.icon end },
                { title = "Qty", key = "qty", align = "right" },
            },
            rows = { { name = "Apple", qty = 3, icon = "food:Apple" }, { name = "Bread", qty = 2, icon = "food:Bread" },
                { name = "Beer", qty = 6, icon = "food:Beer" }, { name = "No icon", qty = 1 } } }))

        c = card(p, "Checkbox, Radio, Toggle, Dropdown, ComboBox and Accordion", "icon sits between the indicator and the text; in Dropdown/ComboBox options ({ text, icon }) it appears in the field (Dropdown) and in the list; in Accordion, in addSection(..., { icon = ... }).")
        r = row(c, 16)
        r:add(GUI.Checkbox.new(autoW({ text = "Save", icon = "diskette", checked = true })))
        r:add(GUI.Radio.new(autoW({ text = "Network", icon = "server", group = "ico", checked = true })))
        r:add(GUI.Radio.new(autoW({ text = "Disk", icon = "drive", group = "ico" })))
        r:add(GUI.Toggle.new(autoW({ text = "Lock", icon = "lock" })))
        r:add(GUI.Checkbox.new(autoW({ text = "Disabled", icon = "cross", enabled = false })))
        r = row(c, 12)
        local opts = { { text = "Apple", icon = "food:Apple" }, { text = "Bread", icon = "food:Bread" },
            { text = "Beer", icon = "food:Beer" } }
        r:add(GUI.Dropdown.new({ options = opts, selected = 1, layoutProps = { width = 160, height = "auto" } }))
        r:add(GUI.ComboBox.new({ options = opts, text = "Apple", layoutProps = { width = 160, height = "auto" } }))
        local acc = c:add(GUI.Accordion.new({ multiple = true, layoutProps = { height = "auto" } }))
        acc:addSection("Files", GUI.Label.new({ text = "  content", h = 24 }), { icon = "folder", open = true })
        acc:addSection("Images", GUI.Label.new({ text = "  content", h = 24 }), { icon = "picture" })
        acc:addSection("Locked", GUI.Label.new({ text = "  content", h = 24 }), { icon = "lock", enabled = false })

        c = card(p, "Menu and Window", "Menu items with icon (the marker column widens by itself); windows with icon in the title bar.")
        r = row(c)
        local mb = r:add(GUI.Button.new(autoW({ text = "Menu with icons", icon = "application_form" })))
        mb:on("action", function()
            local bx, by = mb:getGlobalPosition()
            GUI.Menu.show(gui, {
                { text = "New", icon = "page_white", shortcut = "Ctrl+N", action = function() say("Menu: New") end },
                { text = "Open", icon = "folder", shortcut = "Ctrl+O", action = function() say("Menu: Open") end },
                { text = "Save", icon = "diskette", shortcut = "Ctrl+S", action = function() say("Menu: Save") end },
                { separator = true },
                { text = "No icon", checked = true },
                { text = "Disabled", icon = "lock", enabled = false },
            }, bx, by + mb.h)
        end)
        local wn = 0
        local wb = r:add(GUI.Button.new(autoW({ text = "Window with icon", icon = "application" })))
        wb:on("action", function()
            wn = wn + 1
            local win = gui:createWindow({ title = "Window" .. wn, icon = "folder_page", x = 280 + wn * 24 % 200,
                y = 140 + wn * 24 % 160, w = 260, h = 140 })
            win:add(GUI.Label.new({ text = "The icon is in the title bar.", icon = "information", layoutProps = AUTO }))
        end)
        addPage(p, "Icons")
    end

    -- Page: Graphs ---------------------------------------------------------------------------
    do
        local p = page("Node graphs", "GraphEditor: nodes with ports, curved links, pan and zoom (Blender / Shader Graph style).")
        local c = card(p, "GraphEditor", "Drag from one port to another to link (compatible types only; no cycles). Drag the background to box-select (Shift adds); middle or right button pans the view; the wheel zooms. Delete removes; Ctrl+A selects all; Home frames the view. Dropping a link on empty space creates a node.")
        local ge = c:add(GUI.GraphEditor.new({ snap = 4, layoutProps = { height = 360 } }))

        -- Body of a node that shows a color sample.
        local function swatch(col)
            return function(r, _, x, y, w, h, z)
                r:rect(x + 8 * z, y + 2 * z, w - 16 * z, h - 4 * z, col, 3 * z)
            end
        end
        ge:addNode({ id = "color", title = "Color", x = 30, y = 40, color = { 0.65, 0.5, 0.1 },
            outputs = { { name = "RGB", type = "color" } }, bodyHeight = 26, draw = swatch({ 0.95, 0.55, 0.2 }) })
        ge:addNode({ id = "tex", title = "Texture", x = 30, y = 190, color = { 0.7, 0.4, 0.15 },
            outputs = { { name = "RGB", type = "color" }, { name = "Alpha", type = "float" } } })
        ge:addNode({ id = "mix", title = "Mix", x = 270, y = 80, color = { 0.2, 0.5, 0.35 },
            inputs = { { name = "A", type = "color" }, { name = "B", type = "color" }, { name = "Factor", type = "float" } },
            outputs = { { name = "Result", type = "color" } } })
        ge:addNode({ id = "out", title = "Output", x = 520, y = 110, color = { 0.6, 0.2, 0.25 },
            inputs = { { name = "Color", type = "color" }, { name = "Opacity", type = "float" } } })
        ge:connect("color", 1, "mix", 1)
        ge:connect("tex", 1, "mix", 2)
        ge:connect("tex", 2, "mix", 3)
        ge:connect("mix", 1, "out", 1)

        local count = 0
        ge:on("connect", function(ev) say("Linked" .. ev.link.fromNode .. " → " .. ev.link.toNode) end)
        ge:on("disconnect", function(ev) say("Unlinked" .. ev.link.fromNode .. " → " .. ev.link.toNode) end)
        ge:on("select", function(ev) say(#ev.selection .. " node(s) selected") end)
        ge:on("linkrelease", function(ev)
            count = count + 1
            local node = ge:addNode({ title = "Node" .. count, x = ev.x, y = ev.y,
                inputs = { { name = "Input", type = "any" } }, outputs = { { name = "Output", type = "any" } } })
            local ok = false
            if ev.output then ok = ge:connect(ev.node.id, ev.port, node.id, 1) ~= nil
            else ok = ge:connect(node.id, 1, ev.node.id, ev.port) ~= nil end
            say(ok and "Node created and linked" or "Node created")
        end)
        addPage(p, "Graphs")
    end

    -- Page: Bars, pickers and dialogs --------------------------------------------------------
    do
        local p = page("Bars, pickers and dialogs", "Toolbar and StatusBar frame an application window; ColorPicker and Dialog are the ready-made modals.")
        local c

        c = card(p, "Toolbar", "Buttons, toggles, radio groups (Left/Center/Right), separators, a flexible space and embedded widgets. "
            .. "Left/Right move the focus. Shrink the window: what does not fit moves into the \"more\" menu.")
        local bar = c:add(GUI.Toolbar.new({ layoutProps = { height = 34 }, items = {
            { id = "new", text = "New", icon = "page_white", shortcut = "Ctrl+N" },
            { id = "open", text = "Open", icon = "folder" },
            { id = "save", text = "Save", icon = "disk", shortcut = "Ctrl+S" },
            { separator = true },
            { id = "cut", icon = "cut", tooltip = "Cut", shortcut = "Ctrl+X" },
            { id = "copy", icon = "page_copy", tooltip = "Copy", shortcut = "Ctrl+C" },
            { id = "paste", icon = "page_paste", tooltip = "Paste", shortcut = "Ctrl+V", enabled = false },
            { separator = true },
            { id = "bold", text = "Bold", toggle = true },
            { id = "italic", text = "Italic", toggle = true },
            { separator = true },
            { id = "left", text = "Left", toggle = true, group = "align", checked = true },
            { id = "center", text = "Center", toggle = true, group = "align" },
            { id = "right", text = "Right", toggle = true, group = "align" },
            { spacer = true },
            { widget = GUI.Dropdown.new({ options = { "Small", "Medium", "Large" }, selected = 2, layoutProps = { width = 90 } }) },
        } }))
        bar:on("action", function(ev)
            say("Toolbar: " .. ev.id)
            if ev.id == "copy" then bar:setItemEnabled("paste", true) end
        end)
        bar:on("change", function(ev) say(string.format("Toolbar: %s %s", ev.id, ev.checked and "on" or "off")) end)

        c = card(p, "StatusBar", "Segments with their own width, alignment and click. The first one is the message: `say` shows a temporary text.")
        local sb = c:add(GUI.StatusBar.new({ layoutProps = { height = 24 }, segments = {
            { id = "message", text = "Ready" },
            { id = "cursor", text = "Ln 1, Col 1", width = 100, align = "center" },
            { id = "mode", text = "INSERT", width = 80, clickable = true, tooltip = "Click to switch" },
            { id = "count", text = "0 clicks", width = 90, align = "right" },
        } }))
        local clicks = 0
        sb:on("action", function(ev)
            if ev.id == "mode" then
                local seg = sb:getSegment("mode")
                sb:setSegment("mode", seg and seg.text == "INSERT" and "OVERWRITE" or "INSERT")
            end
        end)
        local sbRow = row(c, 8)
        local sayBtn = sbRow:add(GUI.Button.new(autoW({ text = "Say something" })))
        sayBtn:on("action", function()
            clicks = clicks + 1
            sb:say("Saved at " .. os.date("%H:%M:%S"), 2.5)
            sb:setSegment("count", clicks .. " clicks")
        end)
        local setBtn = sbRow:add(GUI.Button.new(autoW({ text = "Set message" })))
        setBtn:on("action", function() sb:setText("Message set at " .. os.date("%H:%M:%S")) end)

        c = card(p, "ColorPicker", "Saturation/value plane, hue and alpha bars, hex and RGBA fields, the previous color (click it to go back) and a palette. "
            .. "Also as a window: GUI.ColorPicker.show.")
        local pr = row(c, 14)
        local picker = pr:add(GUI.ColorPicker.new({ color = { 0.95, 0.55, 0.2, 1 }, w = 260, h = 340,
            palette = { "#e74c3c", "#e67e22", "#f1c40f", "#2ecc71", "#1abc9c", "#3498db", "#9b59b6", "#ecf0f1", "#34495e" },
            layoutProps = { width = 260, height = 340 } }))
        local side = GUI.Container.new({ transparent = true, layoutProps = { width = "auto", height = "auto" } })
        side:setLayout("flex", { direction = "column", gap = 8 })
        pr:add(side)
        local readout = side:add(GUI.Label.new({ text = picker:getHex(), layoutProps = { width = "auto", height = "auto" } }))
        picker:on("change", function(ev)
            readout:setText(string.format("%s   rgba(%d, %d, %d, %.2f)", ev.hex, ev.r * 255 + 0.5, ev.g * 255 + 0.5, ev.b * 255 + 0.5, ev.a))
        end)
        local winBtn = side:add(GUI.Button.new(autoW({ text = "Open in a window..." })))
        winBtn:on("action", function()
            GUI.ColorPicker.show(gui, { title = "Pick a color", color = picker:getColor(),
                onSelect = function(color) picker:setColor(color); say("Picked " .. picker:getHex()) end,
                onCancel = function() say("Color picker: canceled") end })
        end)

        c = card(p, "Dialogs", "GUI.Dialog.confirm / alert / prompt / show: modal, sized to the message, Enter presses the default button, "
            .. "Esc cancels.")
        local dr = row(c, 8)
        local function dlgBtn(text, fn)
            local b = dr:add(GUI.Button.new(autoW({ text = text })))
            b:on("action", fn)
        end
        dlgBtn("Confirm", function()
            GUI.Dialog.confirm(gui, { title = "Quit", message = "Do you want to quit without saving the document?",
                confirmText = "Quit", onConfirm = function() say("Dialog: confirmed") end,
                onCancel = function() say("Dialog: canceled") end })
        end)
        dlgBtn("Dangerous confirm", function()
            GUI.Dialog.confirm(gui, { title = "Delete file", danger = true, defaultCancel = true, confirmText = "Delete",
                message = "\"notes.txt\" will be deleted permanently. This cannot be undone.",
                onConfirm = function() say("Dialog: deleted") end })
        end)
        dlgBtn("Alert", function()
            GUI.Dialog.alert(gui, { title = "Saved", message = "The file was saved.", onClose = function() say("Dialog: closed") end })
        end)
        dlgBtn("Prompt", function()
            GUI.Dialog.prompt(gui, { title = "Rename", message = "New name for the file:", text = "untitled.txt",
                validate = function(text)
                    if text:match("^%s*$") then return false, "The name cannot be empty." end
                    return true
                end,
                onSubmit = function(text) say("Dialog: renamed to " .. text) end })
        end)
        dlgBtn("Three buttons", function()
            GUI.Dialog.show(gui, { title = "Unsaved changes", message = "Save the changes before closing?", buttons = {
                { text = "Save", value = "save", default = true }, { text = "Discard", value = "discard" },
                { text = "Cancel", value = "cancel", cancel = true } },
                onResult = function(value) say("Dialog: " .. tostring(value)) end })
        end)

        addPage(p, "Bars and dialogs")
    end

    -- Page: Windows --------------------------------------------------------------------------
    do
        local p = page("Windows", "Independent windows: drag by the title bar, resize by the edges, click to bring to front.")
        local n = 0

        local c = card(p, "Regular window", "Each click opens a new window with a text field, a multiline area and a button.")
        local open = c:add(GUI.Button.new(autoW({ text = "New window" })))
        open:on("action", function()
            n = n + 1
            local ed = gui:createWindow({ title = "Editor " .. n, x = 260 + n * 24 % 200, y = 120 + n * 24 % 160, w = 320, h = 280 })
            ed.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            local greeting = ed:add(GUI.Label.new({ text = "Type your name:", layoutProps = AUTO }))
            local name = ed:add(GUI.TextInput.new({ placeholder = "Name", layoutProps = AUTO }))
            ed:add(GUI.TextArea.new({ placeholder = "Notes", rows = 4, layoutProps = AUTO }))
            local hello = ed:add(GUI.Button.new({ text = "Greet", layoutProps = AUTO }))
            local function greet()
                local t = name:getText()
                greeting:setText(#t > 0 and ("Hello," .. t .. "!") or "Type your name:")
            end
            hello:on("action", greet)
            name:on("submit", greet)
        end)

        c = card(p, "Apps", "Complete programs built only with the library's widgets (examples/apps/): each click opens a new window.")
        local apps = 0
        local function openApp(module)
            apps = apps + 1
            local off = (apps - 1) % 6 * 28
            require("love-gui.examples.apps." .. module).build(gui, { window = { x = 90 + off, y = 40 + off } })
        end
        local ab = c:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        ab:setLayout("flex", { direction = "row", gap = 8 })
        local editorBtn = ab:add(GUI.Button.new(autoW({ text = "Text editor" })))
        editorBtn:on("action", function() openApp("text_editor") end)
        local pickerBtn = ab:add(GUI.Button.new(autoW({ text = "Color picker" })))
        pickerBtn:on("action", function() openApp("color_picker") end)
        local shaderBtn = ab:add(GUI.Button.new(autoW({ text = "Shader editor" })))
        shaderBtn:on("action", function() openApp("shader_editor") end)

        c = card(p, "Modal window", "A veil blocks the rest; Esc/click outside or OK close it.")
        local mb = c:add(GUI.Button.new(autoW({ text = "Open modal" })))
        mb:on("action", function()
            local dlg = gui:createWindow({ title = "Confirm", x = 360, y = 220, w = 260, h = 130,
                modal = true, resizable = false, minimizable = false, maximizable = false })
            dlg.content:setLayout("flex", { direction = "column", gap = 8, padding = 10 })
            dlg:add(GUI.Label.new({ text = "This window is modal.", layoutProps = AUTO }))
            local ok = dlg:add(GUI.Button.new({ text = "OK", layoutProps = AUTO }))
            ok:on("action", function() dlg:close() end)
            dlg:on("outsideclick", function() dlg:close() end)
        end)

        c = card(p, "File dialog", "GUI.FileDialog.show: open, save (with filter and overwrite confirmation) and choose folder, over love.filesystem. The minimal look is the default; rich = true adds file-type icons, sizes and icon buttons.")
        local fr = c:add(GUI.Container.new({ transparent = true, layoutProps = { height = 28 } }))
        fr:setLayout("flex", { direction = "row", gap = 8 })
        local filters = { { name = "Text", patterns = { "*.txt", "*.md" } }, { name = "Lua", patterns = { "*.lua" } },
            { name = "All", patterns = { "*" } } }
        local function fileBtn(text, mode, extra)
            local b = fr:add(GUI.Button.new(autoW({ text = text })))
            b:on("action", function()
                local opts = { mode = mode, filters = filters,
                    onSelect = function(path) say(mode .. ": /" .. path) end,
                    onCancel = function() say(mode .. ": canceled") end }
                for k, v in pairs(extra or {}) do opts[k] = v end
                GUI.FileDialog.show(gui, opts)
            end)
        end
        fileBtn("Open...", "open")
        fileBtn("Save as...", "save", { name = "nota.txt" })
        fileBtn("Choose folder...", "directory")
        fileBtn("Open (rich)...", "open", { rich = true })
        fileBtn("Save as (rich)...", "save", { name = "nota.txt", rich = true })

        c = card(p, "Thousands of children", "5 thousand buttons in a scrollable container: drawing and mouse only for what is visible.")
        local mb2 = c:add(GUI.Button.new(autoW({ text = "Open window" })))
        mb2:on("action", function()
            local w = gui:createWindow({ title = "Thousands of children", x = 200, y = 100, w = 440, h = 300 })
            w.content:setLayout("flex", { direction = "column", gap = 4, padding = 4 })
            local info = w:add(GUI.Label.new({ text = "Scroll and click a button", layoutProps = AUTO }))
            local panel = w:add(GUI.Container.new({ overflow = "auto", layoutProps = { grow = 1 } }))
            local COUNT, COLS = 5000, 12
            for i = 1, COUNT do
                local b = GUI.Button.new({ text = tostring(i), w = 56, h = 22,
                    x = ((i - 1) % COLS) * 60, y = math.floor((i - 1) / COLS) * 26 })
                b:on("action", function() info:setText("Button" .. i .. " de " .. COUNT) end)
                panel:add(b)
            end
        end)

        c = card(p, "Console", "GUI.Console.window: LogView + command field with history (↑/↓). Try help, echo, log, theme and clear.")
        local cb = c:add(GUI.Button.new(autoW({ text = "Open console" })))
        cb:on("action", function()
            local _, con = GUI.Console.window(gui, { title = "Console", x = 120, y = 90 })
            con:info("Type help to see the commands.")
            con:register("echo", function(args) return table.concat(args, " ") end, "echoes the arguments")
            con:register("log", function(args)
                local level = args[1] or "info"
                con:print(table.concat(args, " ", 2), level)
            end, "log <level> <text> (info, warn, error, success, debug)")
            con:register("theme", function(args)
                if not args[1] then return "usage: theme <name>" end
                gui:setTheme(args[1])
            end, "switches the theme")
        end)

        c = card(p, "Window Docking & Tab Grouping", "Enable docking and drag windows to the screen edges (left/right/top/bottom) or onto another window's titlebar/compass to group them as tabs. Drag tabs vertically out to tear off.")
        local dr = row(c, 8)
        local dockToggle = dr:add(GUI.Toggle.new(autoW({ text = "Docking enabled", checked = gui:getWindowManager().docking })))
        dockToggle:on("change", function(ev)
            gui:setDocking(ev.value)
            say("Docking: " .. (ev.value and "on" or "off"))
        end)
        local spawnGroupBtn = dr:add(GUI.Button.new(autoW({ text = "Spawn Tabbed Windows" })))
        spawnGroupBtn:on("action", function()
            gui:setDocking(true)
            dockToggle:setChecked(true)
            local w1 = gui:createWindow({ title = "Inspector", icon = "application_view_list", x = 220, y = 90, w = 300, h = 220 })
            w1.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            w1:add(GUI.Label.new({ text = "Drag another window onto my title bar or compass, or drag my tab out!", wrap = true, layoutProps = AUTO }))
            local w2 = gui:createWindow({ title = "Properties", icon = "cog", x = 260, y = 120, w = 300, h = 220 })
            w2.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            w2:add(GUI.Label.new({ text = "Grouped tab window. Drag horizontally to reorder, or pull down to undock.", wrap = true, layoutProps = AUTO }))
            w2:dock("tab", w1)
            say("Spawned tabbed window group")
        end)

        c = card(p, "Workspaces (Virtual Desktops)",
            "Windows and elements check their workspace ID against the context's active state. Those in another state do not draw or update. allWorkspaces = true appears and updates in every state.")
        local wsInfoRow = row(c, 8)
        local wsStatus = wsInfoRow:add(GUI.Label.new({ text = "Active workspace: " .. tostring(gui:getWorkspace()), layoutProps = AUTO }))

        local wsBtnRow = row(c, 8)
        for _, id in ipairs({ 1, 2, 3 }) do
            local btn = wsBtnRow:add(GUI.Button.new(autoW({ text = "Workspace " .. id, icon = "application_double" })))
            btn:on("action", function()
                gui:setWorkspace(id)
                wsStatus:setText("Active workspace: " .. tostring(id))
                say("Switched to Workspace " .. id)
            end)
        end

        local spawnRow = row(c, 8)
        local spawnBtn = spawnRow:add(GUI.Button.new(autoW({ text = "Spawn Workspace Demo Windows", icon = "application_cascade" })))
        spawnBtn:on("action", function()
            -- Window 1 (Workspace 1)
            local w1 = gui:createWindow({
                title = "Workspace 1: Editor", icon = "page_white_code",
                workspace = 1, x = 200, y = 100, w = 310, h = 180,
            })
            w1.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            w1:add(GUI.Label.new({ text = "Workspace: 1", icon = "information", layoutProps = AUTO }))
            w1:add(GUI.Label.new({ text = "Only draws and updates in Workspace 1.", wrap = true, layoutProps = AUTO }))
            local tick1 = 0
            local lbl1 = w1:add(GUI.Label.new({ text = "Ticks: 0", layoutProps = AUTO }))
            function lbl1:updateSelf()
                tick1 = tick1 + 1
                self:setText("Ticks: " .. tick1 .. " (updates in WS 1)")
            end

            -- Window 2 (Workspace 2)
            local w2 = gui:createWindow({
                title = "Workspace 2: Game Scene", icon = "application",
                workspace = 2, x = 240, y = 140, w = 310, h = 180,
            })
            w2.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            w2:add(GUI.Label.new({ text = "Workspace: 2", icon = "information", layoutProps = AUTO }))
            w2:add(GUI.Label.new({ text = "Only draws and updates in Workspace 2.", wrap = true, layoutProps = AUTO }))
            local tick2 = 0
            local lbl2 = w2:add(GUI.Label.new({ text = "Ticks: 0", layoutProps = AUTO }))
            function lbl2:updateSelf()
                tick2 = tick2 + 1
                self:setText("Ticks: " .. tick2 .. " (updates in WS 2)")
            end

            -- Window 3 (All Workspaces / Pinned)
            local wAll = gui:createWindow({
                title = "Pinned: System Monitor", icon = "note_pin",
                allWorkspaces = true, x = 280, y = 180, w = 310, h = 180,
            })
            wAll.content:setLayout("flex", { direction = "column", gap = 6, padding = 8 })
            wAll:add(GUI.Label.new({ text = "allWorkspaces = true", icon = "accept_button", layoutProps = AUTO }))
            wAll:add(GUI.Label.new({ text = "Visible and updating across ALL workspaces!", wrap = true, layoutProps = AUTO }))
            local tickAll = 0
            local lblAll = wAll:add(GUI.Label.new({ text = "Ticks: 0", layoutProps = AUTO }))
            function lblAll:updateSelf()
                tickAll = tickAll + 1
                self:setText("Ticks: " .. tickAll .. " (updates in all workspaces)")
            end

            say("Spawned Workspace Demo (WS 1, WS 2 & All Workspaces)")
        end)

        addPage(p, "Windows")
    end

    -- Page: Core -----------------------------------------------------------------------------
    do
        local p = page("Core", "Element system behaviors: mouse capture, event propagation, clipping and focus.")

        local function box(name, x, y, w, h)
            local b = GUI.Button.new({ text = name, x = x, y = y, w = w, h = h })
            return b
        end
        local function stage(parent, title, hint, height)
            local c = card(parent, title, hint)
            local s = GUI.Container.new({ layoutProps = { height = height } })
            c:add(s)
            return s
        end

        local dragStage = stage(p, "Drag with capture", "The box keeps being dragged even with the mouse outside it.", 120)
        local drag = box("drag-me", 20, 20, 150, 60)
        drag:on("mousedown", function(ev)
            drag:captureMouse()
            drag.grabX, drag.grabY = ev.lx, ev.ly
            drag.dragging = true
        end)
        drag:on("mousemove", function(ev)
            if drag.dragging then
                local sx, sy = dragStage:getGlobalPosition()
                -- The stage clips the children: without a limit, the box would vanish when going past the edge
                -- (the mouse stays captured, only the box is restricted to the stage).
                local nx = math.max(0, math.min(dragStage.w - drag.w, ev.x - sx - drag.grabX))
                local ny = math.max(0, math.min(dragStage.h - drag.h, ev.y - sy - drag.grabY))
                drag:setPosition(nx, ny)
            end
        end)
        drag:on("mouseup", function() drag.dragging = false; drag:releaseMouse() end)
        dragStage:add(drag)

        local bubbleStage = stage(p, "Propagation", "A click on the child also reaches the parent (bubbling).", 130)
        -- The parent's text stays vertically centered; the child takes only the bottom half
        -- (and the parent's text on the right) so one does not cover the other.
        local parent = box("parent", 20, 10, 260, 110)
        parent.align = "right"
        local child = box("child", 10, 60, 120, 40)
        local pc, cc = 0, 0
        parent:on("click", function() pc = pc + 1; parent:setText("parent:" .. pc) end)
        child:on("click", function() cc = cc + 1; child:setText("child:" .. cc) end)
        parent:add(child)
        bubbleStage:add(parent)

        local clipStage = stage(p, "Nested clipping", "A child larger than the panel is clipped by its edges.", 130)
        local clip = GUI.Container.new({ x = 20, y = 15, w = 180, h = 100 })
        local big = box("child larger than the panel", 70, 30, 220, 90)
        big.align = "left" -- the start of the text stays visible; the end is cut off by the panel
        clip:add(big)
        clipStage:add(clip)

        local dndCard = card(p, "Native Drag & Drop + OS File Drop (love.filedropped)",
            "Drag inventory slots onto each other, reorder items in the List, or drop files from Windows Explorer directly onto the drop zone below.")
        local invRow = row(dndCard, 8)
        local slotItems = { "Sword", "Shield", "Potion", nil }
        local slotBtns = {}
        local function refreshSlots()
            for idx = 1, 4 do
                local item = slotItems[idx]
                local b = slotBtns[idx]
                b:setText(item or ("Slot " .. idx))
                b:setDraggable(item ~= nil, { data = { slot = idx, item = item }, type = "inv_slot", label = item or "" })
            end
        end
        for idx = 1, 4 do
            local b = invRow:add(GUI.Button.new({ w = 96, h = 36, text = "" }))
            b:setDropTarget("inv_slot")
            b:on("drop", function(ev)
                local from = ev.data and ev.data.slot
                if from and from ~= idx then
                    slotItems[from], slotItems[idx] = slotItems[idx], slotItems[from]
                    refreshSlots()
                    say("Swapped slot " .. from .. " ↔ slot " .. idx)
                end
            end)
            slotBtns[idx] = b
        end
        refreshSlots()

        local fileDropList = dndCard:add(GUI.List.new({
            reorderable = true,
            items = { "Drop OS files here (or drag to reorder)", "main.lua", "conf.lua" },
            layoutProps = { height = 90 },
        }))
        fileDropList:on("rowmove", function(ev)
            say("Moved row " .. ev.from .. " → " .. ev.to)
        end)
        fileDropList:on("filedrop", function(ev)
            fileDropList:addItem(ev.path or tostring(ev.file))
            say("File dropped: " .. tostring(ev.path))
        end)
        fileDropList:on("directorydrop", function(ev)
            fileDropList:addItem("[DIR] " .. tostring(ev.path))
            say("Folder dropped: " .. tostring(ev.path))
        end)

        local dslCard = card(p, "Declarative DSL & JSON Layout Loader (gui:build / gui:fromJSON / gui:loadLayout)",
            "Declare screens in pure Lua tables or JSON/JSONC files with two-way state binding, named handlers, and CSS-like selectors.")
        local dslSplit = row(dslCard, 10)
        dslSplit.layoutEngine.align = "stretch"
        local defaultJSON = [[{
  // Declarative screen structure (JSONC)
  "type": "VBox",
  "gap": 6,
  "padding": 8,
  "children": [
    { "type": "Label", "text": "Character Setup", "h": "auto", "style": { "fg": "@heading" } },
    { "type": "TextInput", "id": "heroName", "bind": "hero", "placeholder": "Hero name", "h": 26 },
    { "type": "Slider", "id": "powerSlider", "bind": "power", "min": 1, "max": 100, "step": 1, "h": 22 },
    { "type": "Checkbox", "id": "hardcoreChk", "bind": "hardcore", "text": "Hardcore Mode", "h": 22 },
    {
      "type": "HBox",
      "gap": 6,
      "h": 28,
      "children": [
        { "type": "Button", "text": "Apply", "grow": 1, "onAction": "onApply" },
        { "type": "Button", "text": "Reset", "w": 70, "onAction": "onReset" }
      ]
    }
  ]
}]]
        local dslEditor = dslSplit:add(GUI.CodeEditor.new({
            id = "dslEditor",
            language = "json",
            text = defaultJSON,
            layoutProps = { grow = 1, height = 210 },
        }))
        local dslRight = dslSplit:add(GUI.Container.new({
            id = "dslPreview",
            layoutProps = { width = 240, height = 210 },
            padding = 4,
            overflow = "auto",
        }))
        dslRight:setLayout("flex", { direction = "column", gap = 4 })
        local dslState = { hero = "Ayla", power = 75, hardcore = true }
        local previewNode = nil
        local function rebuildDSLPreview()
            if previewNode and not previewNode._destroyed then
                previewNode:destroy()
                previewNode = nil
            end
            local ok, err = pcall(function()
                previewNode = dslRight:build(dslEditor:getText(), {
                    state = dslState,
                    handlers = {
                        onApply = function()
                            say(string.format("DSL State -> hero=%s, power=%d, hardcore=%s",
                                tostring(dslState.hero), dslState.power or 0, tostring(dslState.hardcore)))
                        end,
                        onReset = function()
                            dslRight:setValues({ hero = "Ayla", power = 75, hardcore = true })
                            dslState.hero, dslState.power, dslState.hardcore = "Ayla", 75, true
                            say("DSL values reset")
                        end,
                    },
                })
            end)
            if not ok then
                previewNode = dslRight:add(GUI.Label.new({ text = tostring(err), wrap = true, layoutProps = AUTO }))
            end
        end
        rebuildDSLPreview()
        local dslBtnRow = row(dslCard, 8)
        local rebuildBtn = dslBtnRow:add(GUI.Button.new(autoW({ id = "dslRebuildBtn", text = "Rebuild from JSON", icon = "arrow_refresh" })))
        rebuildBtn:on("action", function()
            rebuildDSLPreview()
            say("Rebuilt preview from JSON")
        end)

        addPage(p, "Core")
    end

    -- Navigation -----------------------------------------------------------------------------
    nav:setItems(names)
    local pageMap = {}
    for i, name in ipairs(names) do pageMap[name] = pages[i] end

    local function showPage(targetPage)
        for _, pg in ipairs(pages) do pg.visible = (pg == targetPage) end
        stage:invalidateLayout()
    end

    nav:on("rowmove", function(ev)
        local moved = table.remove(pages, ev.from)
        table.insert(pages, ev.to, moved)
    end)

    nav:on("change", function(ev)
        local i = ev.indices and ev.indices[1]
        if i then
            local item = nav:getItem(i)
            local name = type(item) == "table" and item.text or tostring(item or "")
            local p = pageMap[name] or pages[i]
            if p then
                showPage(p)
                say(name)
            end
        end
    end)
    nav:select(1)
    showPage(pages[1])

    -- Status bar -----------------------------------------------------------------------------
    status = GUI.StatusBar.new({ layoutProps = { height = 24 }, segments = {
        { id = "message", text = "Ready" },
        { id = "perf", width = 330, align = "right" },
        { id = "debug", text = "F12 debug", width = 90 },
    } })
    -- FPS and GC memory (render/stats.lua); fixed width so the text does not shift the rest of the bar.
    local perf = status:getSegment("perf")
    local stats = Stats.new()
    function perf:updateSelf(dt)
        stats:tick(dt)
        -- Fixed width and one line: the new text does not change the layout. `setText` would invalidate the whole
        -- tree (relayout of hundreds of KB) on every update of the meter, skewing the reading.
        self.text = stats:format()
    end
    app:add(status)

    function app:resize(w, h) self:setSize(w, h) end
    return app
end

return Showcase
