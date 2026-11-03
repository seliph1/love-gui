---@diagnostic disable
local GUI = require("love-gui.gui")
local A = require("love-gui.testing.assertions")

local T = {}

T["json: decode and encode primitives, arrays, objects, escapes, comments, trailing commas"] = function()
    local raw = [[
    {
        // Single-line comment
        "title": "Settings\nScreen",
        "unicode": "\u0041\u00e9\uD83D\uDE00",
        /* Multi-line
           block comment */
        "dims": [ 320, 240.5, -10, 1e2, ],
        "flags": { "fullscreen": true, "vsync": false, "extra": null, },
    }
    ]]
    local data = GUI.JSON.decode(raw)
    A.eq(data.title, "Settings\nScreen")
    A.eq(data.unicode, "Aé😀")
    A.eq(#data.dims, 4)
    A.eq(data.dims[1], 320)
    A.eq(data.dims[2], 240.5)
    A.eq(data.dims[3], -10)
    A.eq(data.dims[4], 100)
    A.eq(data.flags.fullscreen, true)
    A.eq(data.flags.vsync, false)
    A.eq(data.flags.extra, nil)

    local encoded = GUI.JSON.encode({ a = 1, b = "hello", c = { true, false } })
    local roundtrip = GUI.JSON.decode(encoded)
    A.eq(roundtrip.a, 1)
    A.eq(roundtrip.b, "hello")
    A.eq(roundtrip.c[1], true)
    A.eq(roundtrip.c[2], false)

    local pretty = GUI.JSON.encode({ x = 10 }, true)
    A.truthy(pretty:find("\n"))
    A.eq(GUI.JSON.decode(pretty).x, 10)

    A.errors(function() GUI.JSON.decode("{ invalid }") end, "JSON decode error")
end

T["dsl: declarative Lua table with positional and explicit types, layout shorthands"] = function()
    local gui = GUI.new({ width = 800, height = 600 })
    local clicked = false

    local win, refs = gui:build({
        "Window",
        id = "mainWin",
        title = "Main Menu",
        x = 50, y = 40, w = 300, h = 240,
        layout = { type = "flex", direction = "column", padding = 10, gap = 8 },
        {
            "Label",
            id = "titleLbl",
            text = "Welcome",
            h = "auto",
        },
        {
            type = "HBox",
            id = "btnRow",
            gap = 6,
            h = 32,
            children = {
                { "Button", id = "playBtn", text = "Play", grow = 1, onAction = function() clicked = true end },
                { "Spacer" },
                { "Button", id = "quitBtn", text = "Quit", w = 80, h = 28 },
            },
        },
    })

    gui:update(0)
    A.eq(win, refs.mainWin)
    A.eq(win.parent, gui:getWindowManager())
    A.eq(refs.titleLbl.text, "Welcome")
    A.eq(refs.playBtn.parent, refs.btnRow)
    A.truthy(refs.playBtn.w > 80) -- grew via `grow = 1`

    -- Trigger Play button click
    local gx, gy = refs.playBtn:getGlobalPosition()
    gui:mousepressed(gx + 5, gy + 5, 1)
    gui:mousereleased(gx + 5, gy + 5, 1)
    A.eq(clicked, true)
end

T["dsl: separation of game logic and screen structure via named handlers and controller"] = function()
    local gui = GUI.new({ width = 800, height = 600 })

    local jsonLayout = [[
    {
        "type": "Window",
        "id": "loginWin",
        "title": "Login",
        "w": 280,
        "h": 200,
        "layout": "vbox",
        "padding": 12,
        "gap": 8,
        "shortcuts": {
            "ctrl+s": "onQuickSubmit"
        },
        "children": [
            { "type": "TextInput", "id": "userField", "placeholder": "Username", "h": 26, "onChange": "userChanged" },
            { "type": "Checkbox", "id": "rememberBox", "text": "Remember me", "checked": true, "h": 22 },
            {
                "type": "Row",
                "gap": 8,
                "h": 30,
                "children": [
                    { "type": "Button", "id": "submitBtn", "text": "Sign In", "class": "primary action", "grow": 1, "onAction": "submitLogin" },
                    { "type": "Button", "id": "cancelBtn", "text": "Cancel", "class": "secondary", "w": 80, "on": { "action": "onCancel" } }
                ]
            }
        ]
    }
    ]]

    local log = {}
    local controller = {
        prefix = "CTRL:",
        submitLogin = function(self, ev, el, refs)
            log[#log + 1] = self.prefix .. "submit:" .. refs.userField:getText()
        end,
        onUserChanged = function(self, ev, el)
            log[#log + 1] = self.prefix .. "user:" .. ev.text
        end,
    }
    local handlers = {
        onCancel = function(ev, el, refs)
            log[#log + 1] = "cancel:" .. el.id
        end,
        onQuickSubmit = function(ev, el, refs)
            log[#log + 1] = "shortcut:" .. el.id
        end,
    }

    local win, refs = gui:fromJSON(jsonLayout, {
        controller = controller,
        handlers = handlers,
    })
    gui:update(0)

    -- Type in userField
    refs.userField:focus()
    gui:textinput("gabriel")
    A.eq(log[#log], "CTRL:user:gabriel")

    -- Click submitBtn
    local bx, by = refs.submitBtn:getGlobalPosition()
    gui:mousepressed(bx + 4, by + 4, 1)
    gui:mousereleased(bx + 4, by + 4, 1)
    A.eq(log[#log], "CTRL:submit:gabriel")

    -- Click cancelBtn
    local cx, cy = refs.cancelBtn:getGlobalPosition()
    gui:mousepressed(cx + 4, cy + 4, 1)
    gui:mousereleased(cx + 4, cy + 4, 1)
    A.eq(log[#log], "cancel:cancelBtn")

    -- Trigger Ctrl+S shortcut scoped to window
    local origDown = love.keyboard.isDown
    love.keyboard.isDown = function(k) return k == "lctrl" or k == "rctrl" end
    gui:keypressed("s")
    love.keyboard.isDown = origDown
    A.eq(log[#log], "shortcut:loginWin")

    -- Test selectors (`getById`, `query`, `queryAll`)
    A.eq(gui:getById("submitBtn"), refs.submitBtn)
    A.eq(win:findById("cancelBtn"), refs.cancelBtn)
    A.eq(win:query("#userField"), refs.userField)
    A.eq(win:query(".primary"), refs.submitBtn)
    A.eq(win:query("Button.secondary"), refs.cancelBtn)
    A.eq(#win:queryAll("Button"), 2)
    A.eq(win:query("#loginWin Row Button.primary"), refs.submitBtn)
end

T["dsl: two-way state binding, getValues and setValues"] = function()
    local gui = GUI.new({ width = 800, height = 600 })
    local gameState = {
        playerName = "Link",
        audio = {
            volume = 0.75,
            muted = false,
        },
        difficulty = "hard",
        quality = 2,
    }

    local panel, refs = gui:build({
        type = "VBox",
        id = "settingsForm",
        w = 320, h = 300,
        gap = 6,
        children = {
            { type = "TextInput", id = "nameInput", bind = "playerName", h = 26 },
            { type = "Slider", id = "volSlider", min = 0, max = 1, bind = "audio.volume", h = 24 },
            { type = "Checkbox", id = "muteCheck", text = "Mute", bind = "audio.muted", h = 24 },
            {
                type = "Dropdown",
                id = "diffDrop",
                bind = "difficulty",
                options = {
                    { text = "Easy", value = "easy" },
                    { text = "Normal", value = "normal" },
                    { text = "Hard", value = "hard" },
                },
                h = 26,
            },
            { type = "Radio", id = "qLow", group = "qualityGroup", text = "Low", value = 1, bind = "quality", h = 22 },
            { type = "Radio", id = "qHigh", group = "qualityGroup", text = "High", value = 2, bind = "quality", h = 22 },
        },
    }, { state = gameState })

    -- Initial values populated from `gameState`
    A.eq(refs.nameInput:getText(), "Link")
    A.eq(refs.volSlider.value, 0.75)
    A.eq(refs.muteCheck.checked, false)
    A.eq(refs.diffDrop:getValue(), "hard")
    A.eq(refs.qLow.checked, false)
    A.eq(refs.qHigh.checked, true)

    -- Modify widgets and verify `gameState` updates automatically
    refs.nameInput:setText("Zelda")
    refs.volSlider:setValue(0.25)
    refs.muteCheck:setChecked(true)
    refs.diffDrop:setSelected(1)
    refs.qLow:setChecked(true)

    A.eq(gameState.playerName, "Zelda")
    A.eq(gameState.audio.volume, 0.25)
    A.eq(gameState.audio.muted, true)
    A.eq(gameState.difficulty, "easy")
    A.eq(gameState.quality, 1)

    -- Test `setValues` and `getValues`
    panel:setValues({
        playerName = "Ganondorf",
        ["audio.volume"] = 0.9,
        ["audio.muted"] = false,
        difficulty = "normal",
    })
    A.eq(refs.nameInput:getText(), "Ganondorf")
    A.eq(refs.volSlider.value, 0.9)
    A.eq(refs.muteCheck.checked, false)
    A.eq(refs.diffDrop:getValue(), "normal")

    local vals = panel:getValues()
    A.eq(vals.playerName, "Ganondorf")
    A.eq(vals["audio.volume"], 0.9)
    A.eq(vals["audio.muted"], false)
    A.eq(vals.difficulty, "normal")
end

T["dsl: composite widgets (Tabs, Accordion, Carousel, ListView, MenuBar, List, Grid)"] = function()
    local gui = GUI.new({ width = 800, height = 600 })
    local menuCalled = false

    local root, refs = gui:build({
        type = "VBox",
        w = 600, h = 500,
        gap = 6,
        children = {
            {
                type = "MenuBar",
                id = "topMenu",
                h = "auto",
                menus = {
                    {
                        text = "File",
                        items = {
                            { text = "Save", shortcut = "Ctrl+S", action = "onSaveMenu" },
                        },
                    },
                },
            },
            {
                type = "Tabs",
                id = "mainTabs",
                w = 580, h = 180,
                selected = 2,
                tabs = {
                    {
                        title = "Tab One",
                        icon = "folder",
                        layout = "vbox",
                        children = {
                            { type = "Label", id = "lblTab1", text = "Inside Tab 1" },
                        },
                    },
                    {
                        title = "Tab Two",
                        id = "tab2Container",
                        layout = "grid",
                        columns = { 100, "1fr" },
                        gap = 4,
                        children = {
                            { type = "Label", text = "Cell 1", col = 1, row = 1 },
                            { type = "Button", id = "btnInTab2", text = "Cell 2", col = 2, row = 1 },
                        },
                    },
                },
            },
            {
                type = "Accordion",
                id = "acc",
                w = 580, h = "auto",
                multiple = true,
                sections = {
                    {
                        title = "Sec A",
                        open = true,
                        layout = "vbox",
                        children = {
                            { type = "Label", id = "secALbl", text = "Hello A", h = 20 },
                        },
                    },
                    {
                        title = "Sec B",
                        open = false,
                        children = {
                            { type = "Label", id = "secBLbl", text = "Hello B", h = 20 },
                        },
                    },
                },
            },
            {
                type = "Carousel",
                id = "car",
                w = 300, h = 80,
                index = 2,
                slides = {
                    { type = "Label", id = "slide1", text = "Slide 1" },
                    { type = "Label", id = "slide2", text = "Slide 2" },
                },
            },
            {
                type = "ListView",
                id = "lv",
                w = 200, h = 60,
                children = {
                    { type = "Label", id = "lvItem1", text = "Item 1", h = 20 },
                    { type = "Label", id = "lvItem2", text = "Item 2", h = 20 },
                },
            },
            {
                type = "List",
                id = "dataList",
                w = 200, h = 60,
                items = { "Alpha", "Beta", "Gamma" },
                selected = 3,
            },
        },
    }, {
        onSaveMenu = function() menuCalled = true end,
    })

    gui:update(0)

    A.eq(refs.mainTabs:getSelected(), 2)
    A.eq(refs.lblTab1:isShown(), false)
    A.eq(refs.btnInTab2:isShown(), true)
    A.eq(refs.acc:isOpen(1), true)
    A.eq(refs.acc:isOpen(2), false)
    A.eq(refs.car:getIndex(), 2)
    A.eq(refs.lvItem1.parent, refs.lv.content)
    A.eq(refs.dataList:getSelectedIndex(), 3)

    -- Trigger MenuBar action
    refs.topMenu.menus[1].items[1].action(refs.topMenu.menus[1].items[1])
    A.eq(menuCalled, true)
end

T["dsl: custom components (function and template table) and file loading (.lua and .json)"] = function()
    local gui = GUI.new({ width = 800, height = 600 })

    -- Register a template component and a function component
    GUI.registerComponent("BadgeButton", {
        type = "Button",
        h = 26,
        style = { radius = 6 },
    })

    GUI.registerComponent("LabeledField", function(props, build)
        return {
            type = "HBox",
            gap = 8,
            h = 28,
            children = {
                { type = "Label", text = props.label or "", w = 90, h = "auto" },
                { type = "TextInput", id = props.fieldId, text = props.default or "", grow = 1, h = 26 },
            },
        }
    end)

    -- Write temporary .json and .lua layout files in LÖVE's save directory
    love.filesystem.write("_test_sub.json", [[
    {
        "type": "BadgeButton",
        "id": "subBtn",
        "text": "Included Action"
    }
    ]])

    love.filesystem.write("_test_screen.lua", [[
    return {
        type = "VBox",
        id = "loadedScreen",
        w = 340, h = 200,
        gap = 8,
        children = {
            { type = "LabeledField", id = "emailRow", fieldId = "emailInput", label = "Email:", default = "user@test.com" },
            { type = "Include", src = "_test_sub.json", text = "Overridden Text" },
        },
    }
    ]])

    local screen, refs = gui:loadLayout("_test_screen.lua")
    gui:update(0)

    A.eq(screen, refs.loadedScreen)
    A.eq(refs.emailInput:getText(), "user@test.com")
    A.eq(refs.subBtn.text, "Overridden Text")
    A.eq(refs.subBtn.style.radius, 6)

    -- Cleanup temporary files and components
    love.filesystem.remove("_test_sub.json")
    love.filesystem.remove("_test_screen.lua")
    GUI.unregisterComponent("BadgeButton")
    GUI.unregisterComponent("LabeledField")
end

T["dsl: auto-measured VBox/HBox inside parent layout and Showcase DSL live rebuild"] = function()
    local gui = GUI.new({ width = 900, height = 650 })
    local Showcase = require("love-gui.examples.showcase")
    Showcase.build(gui)
    gui:update(0)

    -- Switch to the last page ("Core") via the left navigation list
    local nav = gui:query("List")
    A.truthy(nav)
    nav:select(#nav.items)
    gui:update(0)

    local preview = gui:getById("dslPreview")
    local editor = gui:getById("dslEditor")
    local rebuildBtn = gui:getById("dslRebuildBtn")
    A.truthy(preview)
    A.truthy(editor)
    A.truthy(rebuildBtn)

    -- Verify initial preview UI has non-zero bounds and is visible
    local heroInput = preview:getById("heroName")
    local powerSlider = preview:getById("powerSlider")
    local hardcoreChk = preview:getById("hardcoreChk")
    A.truthy(heroInput)
    A.truthy(heroInput.w > 100 and heroInput.h > 15)
    A.truthy(powerSlider.w > 100 and powerSlider.h > 15)
    A.truthy(hardcoreChk.w > 100 and hardcoreChk.h > 15)

    -- Edit the JSON in the CodeEditor and click "Rebuild from JSON"
    editor:setText([[{
        "type": "VBox",
        "gap": 8,
        "padding": 6,
        "children": [
            { "type": "Label", "id": "rebuiltLbl", "text": "Rebuilt Title" },
            {
                "type": "HBox",
                "gap": 6,
                "children": [
                    { "type": "Button", "id": "rebuiltBtn", "text": "Confirm", "grow": 1 }
                ]
            }
        ]
    }]])
    rebuildBtn:emit("action", {})
    gui:update(0)

    local rebuiltLbl = preview:getById("rebuiltLbl")
    local rebuiltBtn = preview:getById("rebuiltBtn")
    A.truthy(rebuiltLbl)
    A.truthy(rebuiltBtn)
    A.eq(rebuiltLbl.text, "Rebuilt Title")
    A.truthy(rebuiltLbl.w > 50 and rebuiltLbl.h > 10)
    A.truthy(rebuiltBtn.w > 100 and rebuiltBtn.h > 15)
end


T["dsl: opção com value = false é lida e definida"] = function()
    local gui = GUI.new({ width = 300, height = 200 })
    local root, refs = GUI.build({
        type = "Container", w = 300, h = 100, children = {
            { type = "Dropdown", id = "drop", options = {
                { text = "Off", value = false }, { text = "On", value = true } } },
        },
    })
    gui.root:add(root)
    local drop = refs.drop
    GUI.DSL.setElementValue(drop, true)
    A.eq(GUI.DSL.getElementValue(drop), true)
    GUI.DSL.setElementValue(drop, false)
    A.eq(drop.selected, 1)
    A.eq(GUI.DSL.getElementValue(drop), false)
end

T["context: fontFallbacks = false desativa os fallbacks globais"] = function()
    GUI.setFontFallbacks("global.ttf")
    local ok, err = pcall(function()
        local off = GUI.new({ width = 100, height = 100, fontFallbacks = false })
        A.eq(#off.fontFallbacks, 0)
        local inherited = GUI.new({ width = 100, height = 100 })
        A.eq(inherited.fontFallbacks[1], "global.ttf")
    end)
    GUI.setFontFallbacks(nil)
    if not ok then error(err, 0) end
end

T["library: o módulo raiz é achado sem depender do nome da pasta"] = function()
    A.truthy(require("love-gui.core.library")() == GUI)
end

return T
