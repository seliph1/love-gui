---@diagnostic disable
-- Tutorial examples (examples/tutorial/): each one is built and driven only through input events,
-- like a real application. It also checks that the code published in docs/tutorial.md is the files'.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")
local Tutorial = require("love-gui.examples.tutorial")
local loadstring = loadstring or load

local T = {}

local function center(el)
    local x, y, w, h = el:getGlobalBounds()
    return x + w / 2, y + h / 2
end

local function clickEl(ctx, el)
    local x, y = center(el)
    H.click(ctx, x, y)
    ctx:update(0)
end

-- First descendant that satisfies `pred`.
local function find(el, pred)
    for _, c in ipairs(el.children) do
        if pred(c) then return c end
        local r = find(c, pred)
        if r then return r end
    end
end

local function button(win, text) return find(win, function(e) return e.styleName == "button" and e.text == text end) end
local function label(win, pat) return find(win, function(e) return e.styleName == "label" and e.text and e.text:find(pat) end) end

-- The working copy may be CRLF (autocrlf on Windows): compare using LF only.
local function lf(s) return (s:gsub("\r\n", "\n")) end

local function build(name, opts)
    local ctx = H.newCtx(opts or { width = 640, height = 480 })
    local win = Tutorial.load(name)(ctx)
    ctx:update(0)
    return ctx, win
end

T["tutorial: every example builds, draws and resizes without errors"] = function()
    for _, name in ipairs(Tutorial.names) do
        local ctx, win = build(name)
        ctx:draw()
        A.truthy(win and win.setTitle, name .. " returns the window")
        win:setSize(win.w + 60, win.h + 40)
        ctx:update(0)
        ctx:draw()
        ctx:destroy()
    end
    A.errors(function() Tutorial.load("nao_existe") end, "unknown example")
end

T["tutorial: counter adds, subtracts and resets"] = function()
    local ctx, win = build("counter")
    local minus, plus, reset = button(win, "-1"), button(win, "+1"), button(win, "Reset")
    A.falsy(minus:isEnabled(), "-1 starts disabled")
    clickEl(ctx, plus); clickEl(ctx, plus)
    A.truthy(label(win, "Clicks: 2"))
    A.truthy(minus:isEnabled())
    clickEl(ctx, minus)
    A.truthy(label(win, "Clicks: 1"))
    clickEl(ctx, reset)
    A.truthy(label(win, "Clicks: 0"))
end

T["tutorial: login validates username and password"] = function()
    local ctx, win = build("login")
    local inputs = {}
    find(win, function(e) if e.styleName == "input" then inputs[#inputs + 1] = e end end)
    local user, pass = inputs[1], inputs[2]
    local enter = button(win, "Sign in")

    clickEl(ctx, enter)
    A.truthy(label(win, "Enter the username"), "empty username")

    user:setText("ana")
    clickEl(ctx, enter)
    A.truthy(label(win, "Wrong password"))

    pass:setText("1234")
    clickEl(ctx, enter)
    A.truthy(label(win, "Welcome, ana"))
end

T["tutorial: settings disable the volume without sound and apply"] = function()
    local ctx, win = build("settings")
    local sound = find(win, function(e) return e.styleName == "checkbox" and e.text == "Sound on" end)
    local volume = find(win, function(e) return e.styleName == "slider" end)
    clickEl(ctx, sound)
    A.falsy(sound.checked)
    A.falsy(volume:isEnabled())
    A.truthy(label(win, "muted"))
    clickEl(ctx, sound)
    A.truthy(volume:isEnabled())

    volume:setValue(30)
    A.truthy(label(win, "Volume: 30"))

    local bar = find(win, function(e) return e.styleName == "progress" end)
    clickEl(ctx, button(win, "Apply"))
    A.eq(bar.value, 1)

    -- Radios of the same group: only one checked.
    local radios = {}
    find(win, function(e) if e.styleName == "radio" then radios[#radios + 1] = e end end)
    clickEl(ctx, radios[3])
    A.truthy(radios[3].checked)
    A.falsy(radios[2].checked)
end

T["tutorial: todo adds, completes and removes"] = function()
    local ctx, win = build("todo")
    local list = find(win, function(e) return e.items ~= nil and e.addItem ~= nil end)
    local input = find(win, function(e) return e.styleName == "input" end)
    A.eq(#list.items, 2)
    A.falsy(button(win, "Remove"):isEnabled())

    input:setText("Buy bread")
    clickEl(ctx, button(win, "Add"))
    A.eq(#list.items, 3)
    A.eq(input:getText(), "", "field cleared")
    A.truthy(label(win, "3 pending"))

    list:select(3)
    ctx:update(0)
    A.truthy(button(win, "Remove"):isEnabled())
    list:emit("activate", { index = 3 })
    A.truthy(list.items[3].done)
    A.truthy(label(win, "2 pending"))

    clickEl(ctx, button(win, "Remove"))
    A.eq(#list.items, 2)

    -- Enter in the field also adds; empty text is ignored.
    input:setText("")
    input:emit("submit", { text = "" })
    A.eq(#list.items, 2)
    input:setText("Outra")
    input:emit("submit", { text = "Outra" })
    A.eq(#list.items, 3)
end

T["tutorial: calculator does the four operations and handles division by zero"] = function()
    local ctx, win = build("calculator")
    local display = find(win, function(e) return e.styleName == "input" end)
    local function press(...)
        for _, k in ipairs({ ... }) do clickEl(ctx, button(win, k)) end
    end

    press("7", "+", "8", "=")
    A.eq(display:getText(), "15")
    press("C", "9", "*", "3", "=")
    A.eq(display:getText(), "27")
    press("C", "1", "0", "/", "4", "=")
    A.eq(display:getText(), "2.5")
    press("C", "5", "-", "8", "=")
    A.eq(display:getText(), "-3")
    press("C", "1", ".", "5", "+", "1", "=")
    A.eq(display:getText(), "2.5")
    press("C", "1", "/", "0", "=")
    A.eq(display:getText(), "Error")
    press("4")
    A.eq(display:getText(), "4", "after the error typing works again")

    -- Keyboard: digits bound to the window.
    press("C")
    clickEl(ctx, button(win, "C")) -- focus inside the window
    ctx:keypressed("6", "6", false)
    ctx:keypressed("2", "2", false)
    A.eq(display:getText(), "62")
    ctx:keypressed("escape", "escape", false)
    A.eq(display:getText(), "0")
end

T["tutorial: dashboard switches pages and follows resizing"] = function()
    local ctx, win = build("dashboard")
    clickEl(ctx, button(win, "Help"))
    A.truthy(label(win, "Drag the window"))
    A.truthy(label(win, "Page: Help"))

    local body = find(win, function(e) return e.layoutProps and e.layoutProps.grow == 1 and #e.children == 2 end)
    local _, _, w1 = body:getGlobalBounds()
    win:setSize(win.w + 100, win.h)
    ctx:update(0)
    local _, _, w2 = body:getGlobalBounds()
    A.eq(w2, w1 + 100, "the body grows with the window")

    clickEl(ctx, button(win, "Quit"))
    A.truthy(win:isDestroyed())
end

T["tutorial: notepad saves, opens and protects changes"] = function()
    local ctx, win = build("notepad")
    local wm = ctx:getWindowManager()
    local area = find(win, function(e) return e.styleName == "textarea" end)
    local FILE = "note.txt"
    love.filesystem.remove(FILE)

    A.truthy(label(win, "note.txt    Lines: 1"))
    area:setText("um\ndois")
    A.truthy(label(win, "%* note.txt    Lines: 2"), "marks modified")

    -- Ctrl+S (focus inside the window) writes the file.
    area:focus()
    local old = GUI.Keyboard.isDown
    GUI.Keyboard.isDown = function(...)
        for _, k in ipairs({ ... }) do if k == "lctrl" then return true end end
        return false
    end
    ctx:keypressed("s", "s", false)
    GUI.Keyboard.isDown = old
    A.truthy(love.filesystem.getInfo(FILE), "Ctrl+S wrote the file")
    A.eq(love.filesystem.read(FILE), "um\ndois")
    A.falsy(label(win, "%* note"), "modified flag cleared after saving")
    area:setText("outro", true)
    ctx:keypressed("o", "o", false) -- without Ctrl: nothing happens
    A.eq(area:getText(), "outro")
    area:setText("outro!") -- changed again
    A.truthy(label(win, "%* note"))

    -- Closing with changes opens the modal dialog and the window stays alive.
    win:close()
    ctx:update(0)
    A.falsy(win:isDestroyed(), "close canceled")
    local dlg = wm:getModal()
    A.truthy(dlg, "modal dialog open")
    clickEl(ctx, button(dlg, "No"))
    A.truthy(dlg:isDestroyed())
    A.falsy(wm:getModal())
    A.falsy(win:isDestroyed())

    -- Answering "Yes" really closes the window.
    win:close()
    ctx:update(0)
    clickEl(ctx, button(wm:getModal(), "Yes"))
    A.truthy(win:isDestroyed())
    love.filesystem.remove(FILE)
end

T["tutorial: contacts adds, sorts and removes"] = function()
    local ctx, win = build("contacts")
    local tbl = find(win, function(e) return e.columns ~= nil and e.rows ~= nil end)
    local tabs = find(win, function(e) return e.addTab ~= nil end)
    A.eq(#tbl.rows, 3)

    -- Selecting enables remove; removing takes out the right row even when sorted.
    tbl:sortBy(tbl.columns[3], true)
    tbl:select(1)
    ctx:update(0)
    A.eq(tbl:getSelectedRow().name, "Carla")
    clickEl(ctx, button(win, "Remove selected"))
    A.eq(#tbl.rows, 2)
    A.eq(tbl.rows[1].name, "Ana")

    tabs:select(2)
    ctx:update(0)
    clickEl(ctx, button(win, "Add"))
    A.eq(#tbl.rows, 2, "an empty name does not add")

    local name = find(win, function(e) return e.styleName == "input" and e:isShown() end)
    name:setText("Dave")
    clickEl(ctx, button(win, "Add"))
    A.eq(#tbl.rows, 3)
    A.eq(tbl.rows[3].name, "Dave")
    A.eq(tabs:getSelected(), 1, "goes back to the list")
end

T["tutorial: custom widget responds to the mouse with capture"] = function()
    local ctx, win = build("custom_widget")
    local meter = find(win, function(e) return e.value == 0.35 end)
    local x, y, w, h = meter:getGlobalBounds()
    ctx:mousemoved(x + w / 2, y + h / 2, 0, 0)
    ctx:mousepressed(x + w / 2, y + h / 2, 1, false, 1)
    A.truthy(math.abs(meter.value - 0.5) < 0.01)
    A.eq(ctx.input.captured, meter)
    ctx:mousemoved(x + w * 3, y + h / 2, 0, 0) -- outside the bounds: keeps receiving
    A.eq(meter.value, 1)
    ctx:mousereleased(x + w * 3, y + h / 2, 1, false, 1)
    A.falsy(ctx.input.captured)
    A.truthy(label(win, "Value: 1.00"))
end

T["tutorial: themes and animation switch the theme and move the box"] = function()
    local ctx, win = build("themes_animation")
    local picker = find(win, function(e) return e.options ~= nil end)
    local light
    for i, name in ipairs(picker.options) do if name == "light" then light = i end end
    A.truthy(light, "light theme listed")
    picker:setSelected(light)
    A.eq(ctx.theme.name, "light")

    local box = find(win, function(e) return e.w == 34 and e.h == 34 end)
    A.eq(box.x, 8)
    clickEl(ctx, button(win, "Move the box"))
    ctx:update(1)
    A.truthy(box.x > 100, "the box moved to the right")
    clickEl(ctx, button(win, "Flash the window"))
    ctx:update(1)
    ctx:update(1)
    A.eq(win.opacity, 1)
end

-- The blocks of docs/tutorial.md that start with `-- file: <path>` are exact copies of the
-- files in examples/tutorial/ (the text below the marker).
T["tutorial: the code in docs/tutorial.md is the example files"] = function()
    local md = love.filesystem.read("love-gui/docs/tutorial.md")
    A.truthy(md, "docs/tutorial.md exists")
    md = lf(md)
    local seen = {}
    for path, body in md:gmatch("```lua\n%-%- file: ([^\n]+)\n(.-)```") do
        local src = love.filesystem.read("love-gui/" .. path)
        A.truthy(src, "cited file exists: " .. path)
        src = lf(src)
        A.eq(body, src, "block of " .. path .. " differs from the file")
        seen[path] = true
    end
    for _, name in ipairs(Tutorial.names) do
        A.truthy(seen["examples/tutorial/" .. name .. ".lua"], "the tutorial does not show " .. name)
    end
end

-- Every ```lua snippet in the documentation (tutorial and README) at least compiles.
T["tutorial: every lua snippet in the documentation compiles"] = function()
    for _, file in ipairs({ "docs/tutorial.md", "README.md" }) do
        local md = love.filesystem.read("love-gui/" .. file)
        A.truthy(md, file .. " exists")
        md = lf(md)
        local n = 0
        for body in md:gmatch("```lua\n(.-)```") do
            n = n + 1
            local fn, err = loadstring(body, file .. " trecho " .. n)
            A.truthy(fn, tostring(err))
        end
        A.truthy(n > 0)
    end
end

return T
