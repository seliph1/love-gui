---@diagnostic disable
-- Tests for the on-screen touch controls: Joystick, TouchButton (+ cooldown), ButtonCluster, TouchPad, TouchSlider,
-- RadialButton and the TouchControls overlay.
local GUI = require("love-gui")
local A = require("love-gui.testing.assertions")
local H = require("love-gui.testing.helpers")

local T = {}
local newCtx = H.newCtx

local function near(a, b, tol, msg)
    tol = tol or 1e-4
    A.truthy(math.abs(a - b) <= tol, (msg or "") .. (" %s != %s (tol %s)"):format(a, b, tol))
end

-- Records the events of a given type fired on `el`.
local function record(el, type)
    local list = {}
    el:on(type, function(ev) list[#list + 1] = ev end)
    return list
end

---------------------------------------------------------------------------
-- Joystick
---------------------------------------------------------------------------

T["joystick: fixed stick reports a normalized vector, clamps at the radius and zeroes on release"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 20, y = 20, radius = 50, deadzone = 0 })
    ctx:add(js)
    ctx:update(0)
    A.eq(js.w, 100)
    local changes, presses, releases = record(js, "change"), record(js, "press"), record(js, "release")

    -- center of the stick is (70, 70); a finger 25 px to the right is half the radius
    ctx:touchpressed(1, 95, 70, 0, 0)
    A.eq(#presses, 1)
    A.truthy(js:isActive())
    near(js.vx, 0.5); near(js.vy, 0); near(js.magnitude, 0.5); near(js.angle, 0)

    -- far beyond the radius: clamped to magnitude 1, pointing down
    ctx:touchmoved(1, 70, 400, 0, 0)
    near(js.vx, 0, 1e-6); near(js.vy, 1); near(js.magnitude, 1); near(js.angle, math.pi / 2)
    local vx, vy = js:getVector()
    near(vy, 1)

    ctx:touchreleased(1, 70, 400, 0, 0)
    A.eq(#releases, 1)
    A.eq(js.vx, 0); A.eq(js.vy, 0); A.eq(js.magnitude, 0)
    A.falsy(js:isActive())
    A.eq(changes[#changes].magnitude, 0, "the last change goes back to zero")
end

T["joystick: deadzone swallows small movements and rescales the rest"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 100, deadzone = 0.2 })
    ctx:add(js)
    ctx:update(0)

    ctx:touchpressed(1, 100 + 10, 100, 0, 0) -- 10% of the radius: inside the deadzone
    A.eq(js.vx, 0); A.eq(js.magnitude, 0)
    ctx:touchmoved(1, 100 + 60, 100, 0, 0)   -- 60%: (0.6 - 0.2) / 0.8 = 0.5
    near(js.vx, 0.5)
    ctx:touchmoved(1, 100 + 100, 100, 0, 0)
    near(js.vx, 1)
    ctx:touchreleased(1, 200, 100, 0, 0)
end

T["joystick: floating stick is centered where the finger lands"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, w = 200, h = 300, mode = "floating", radius = 40, deadzone = 0 })
    ctx:add(js)
    ctx:update(0)

    ctx:touchpressed(1, 120, 200, 0, 0)
    near(js.magnitude, 0, 1e-6, "the touch point is the center")
    ctx:touchmoved(1, 80, 200, 0, 0) -- 40 px left of the landing point = full radius to the left
    near(js.vx, -1); near(js.magnitude, 1)
    ctx:touchreleased(1, 80, 200, 0, 0)
end

T["joystick: a second finger on the same stick is ignored and a different control gets its own"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, deadzone = 0 })
    local btn = GUI.TouchButton.new({ x = 200, y = 0, size = 60 })
    ctx:add(js); ctx:add(btn)
    ctx:update(0)
    local presses = record(btn, "press")

    ctx:touchpressed("a", 75, 50, 0, 0)  -- on the stick
    ctx:touchpressed("b", 30, 50, 0, 0)  -- also on the stick: ignored
    ctx:touchpressed("c", 230, 30, 0, 0) -- on the button, at the same time
    A.eq(js:getPointer(), "a")
    A.eq(#presses, 1)
    A.truthy(btn:isDown())
    near(js.vx, 0.5)

    ctx:touchmoved("b", 0, 50, 0, 0)
    near(js.vx, 0.5, 1e-4, "finger b does not move the stick")

    ctx:touchreleased("c", 230, 30, 0, 0)
    A.falsy(btn:isDown())
    A.truthy(js:isActive())
    ctx:touchreleased("b", 30, 50, 0, 0)
    ctx:touchreleased("a", 75, 50, 0, 0)
    A.falsy(js:isActive())
end

T["joystick: mouse drives it on a desktop, but mouse events synthesized from a touch are ignored"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, deadzone = 0 })
    ctx:add(js)
    ctx:update(0)

    ctx:mousemoved(75, 50, 0, 0)
    ctx:mousepressed(75, 50, 1, false, 1)
    near(js.vx, 0.5)
    ctx:mousemoved(0, 50, -75, 0)             -- outside the widget: still captured
    near(js.vx, -1)
    ctx:mousereleased(0, 50, 1, false, 1)
    A.eq(js.magnitude, 0)

    -- a real device sends both the touch and a mouse event with istouch = true for the same finger
    ctx:touchpressed(1, 75, 50, 0, 0)
    ctx:mousepressed(75, 50, 1, true, 1)
    A.eq(js:getPointer(), 1, "the touch owns the stick")
    ctx:mousereleased(75, 50, 1, true, 1)
    A.truthy(js:isActive(), "the synthesized mouse release does not let go of the finger")
    ctx:touchreleased(1, 75, 50, 0, 0)
    A.falsy(js:isActive())
end

T["joystick: disabling it while held cancels the pointer and zeroes the vector"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, deadzone = 0 })
    ctx:add(js)
    ctx:update(0)
    ctx:touchpressed(1, 90, 50, 0, 0)
    A.truthy(js.magnitude > 0)
    local releases = record(js, "release")
    js:setEnabled(false)
    A.falsy(js:isActive())
    A.eq(js.magnitude, 0)
    A.eq(#releases, 1, "the game still hears the release of a finger taken away by disabling")
    ctx:touchreleased(1, 90, 50, 0, 0)
end

---------------------------------------------------------------------------
-- TouchButton
---------------------------------------------------------------------------

T["touchbutton: press, release and action events"] = function()
    local ctx = newCtx()
    local b = GUI.TouchButton.new({ x = 10, y = 10, size = 80, text = "A" })
    ctx:add(b)
    ctx:update(0)
    local press, release, action = record(b, "press"), record(b, "release"), record(b, "action")

    ctx:touchpressed(1, 50, 50, 0, 0)
    A.eq(#press, 1); A.truthy(b:isDown()); A.truthy(b.pressed)
    ctx:touchreleased(1, 55, 50, 0, 0)
    A.eq(#release, 1); A.truthy(release[1].inside)
    A.eq(#action, 1)
    A.falsy(b:isDown())
end

T["touchbutton: releasing away from the button fires release but not action"] = function()
    local ctx = newCtx()
    local b = GUI.TouchButton.new({ x = 10, y = 10, size = 80 })
    ctx:add(b)
    ctx:update(0)
    local release, action = record(b, "release"), record(b, "action")

    ctx:touchpressed(1, 50, 50, 0, 0)
    ctx:touchmoved(1, 300, 250, 0, 0)
    A.truthy(b:isDown(), "stays pressed while the finger is held")
    ctx:touchreleased(1, 300, 250, 0, 0)
    A.eq(#release, 1); A.falsy(release[1].inside)
    A.eq(#action, 0)
end

T["touchbutton: a press in the corner of the bounding box (outside the circle) is ignored"] = function()
    local ctx = newCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 100 })
    ctx:add(b)
    ctx:update(0)
    local press = record(b, "press")
    ctx:touchpressed(1, 3, 3, 0, 0)
    A.eq(#press, 0)
    A.falsy(b:isActive())
    ctx:touchreleased(1, 3, 3, 0, 0)
end

T["touchbutton: cooldown blocks presses, reports its fraction and fires ready"] = function()
    local ctx = newCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 80, cooldown = 2 })
    ctx:add(b)
    ctx:update(0)
    local press, blocked, ready = record(b, "press"), record(b, "blocked"), record(b, "ready")

    ctx:touchpressed(1, 40, 40, 0, 0)
    A.eq(#press, 1)
    A.truthy(b:isCoolingDown())
    near(b:getCooldownFraction(), 1)
    ctx:touchreleased(1, 40, 40, 0, 0)

    ctx:update(0.5)
    near(b:getCooldown(), 1.5); near(b:getCooldownFraction(), 0.75)

    ctx:touchpressed(2, 40, 40, 0, 0)
    A.eq(#press, 1, "no new press while cooling down")
    A.eq(#blocked, 1)
    A.falsy(b:isActive())
    ctx:touchreleased(2, 40, 40, 0, 0)

    ctx:update(1.6)
    A.falsy(b:isCoolingDown())
    A.eq(#ready, 1)
    A.eq(b:getCooldownFraction(), 0)

    ctx:touchpressed(3, 40, 40, 0, 0)
    A.eq(#press, 2, "pressable again")
    ctx:touchreleased(3, 40, 40, 0, 0)
end

T["touchbutton: startCooldown and resetCooldown can be driven by code"] = function()
    local ctx = newCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 80 })
    ctx:add(b)
    ctx:update(0)
    b:startCooldown() -- no `cooldown` prop and no argument: nothing to start
    A.falsy(b:isCoolingDown())
    b:startCooldown(3)
    A.truthy(b:isCoolingDown())
    b:resetCooldown()
    A.falsy(b:isCoolingDown())
end

T["touchbutton: draws the face, the cooldown pie and its text"] = function()
    local ctx, g = newCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 80, text = "A", cooldown = 5 })
    ctx:add(b)
    ctx:update(0)
    ctx:draw()
    A.truthy(H.countCalls(g, "circle") >= 2, "disc and outline")
    A.eq(H.countCalls(g, "arc"), 0, "no pie while ready")

    ctx:touchpressed(1, 40, 40, 0, 0)
    ctx:touchreleased(1, 40, 40, 0, 0)
    ctx:update(1)
    g.calls = {}
    ctx:draw()
    A.eq(H.countCalls(g, "arc"), 1, "pie while cooling down")
end

---------------------------------------------------------------------------
-- ButtonCluster
---------------------------------------------------------------------------

T["buttoncluster: places buttons in a diamond and forwards their events"] = function()
    local ctx = newCtx()
    local cl = GUI.ButtonCluster.new({
        x = 0, y = 0, size = 200, buttonRadius = 30,
        buttons = { { id = "jump", text = "A" }, { id = "hit", text = "B" }, { id = "use", text = "X" }, { id = "dash", text = "Y" } },
    })
    ctx:add(cl)
    ctx:update(0)

    -- reach = 100 - 30 = 70: bottom, right, left, top around the center (100, 100)
    local function center(id)
        local b = cl:getButton(id)
        return b.x + b.w / 2, b.y + b.h / 2
    end
    local x, y = center("jump"); near(x, 100); near(y, 170)
    x, y = center("hit"); near(x, 170); near(y, 100)
    x, y = center("use"); near(x, 30); near(y, 100)
    x, y = center("dash"); near(x, 100); near(y, 30)

    local press, release = record(cl, "press"), record(cl, "release")
    ctx:touchpressed(1, 100, 170, 0, 0)
    A.eq(#press, 1)
    A.eq(press[1].item.id, "jump"); A.eq(press[1].index, 1)
    A.truthy(cl:isDown("jump")); A.falsy(cl:isDown("hit"))
    ctx:touchreleased(1, 100, 170, 0, 0)
    A.eq(#release, 1)
    A.falsy(cl:isDown("jump"))
end

T["buttoncluster: several fingers hold different buttons at once, gaps do not take touches"] = function()
    local ctx = newCtx()
    local look = GUI.TouchPad.new({ x = 0, y = 0, w = 200, h = 200 })
    local cl = GUI.ButtonCluster.new({
        x = 0, y = 0, size = 200, buttonRadius = 30,
        buttons = { { id = "a", position = "bottom" }, { id = "b", position = "right" } },
    })
    ctx:add(look); ctx:add(cl)
    ctx:update(0)

    ctx:touchpressed(1, 100, 170, 0, 0) -- a
    ctx:touchpressed(2, 170, 100, 0, 0) -- b
    A.truthy(cl:isDown("a")); A.truthy(cl:isDown("b"))
    ctx:touchpressed(3, 100, 100, 0, 0) -- the empty middle falls through to the pad underneath
    A.eq(look:getPointer(), 3)
    ctx:touchreleased(1, 100, 170, 0, 0)
    ctx:touchreleased(2, 170, 100, 0, 0)
    ctx:touchreleased(3, 100, 100, 0, 0)
    A.falsy(cl:isDown("a")); A.falsy(cl:isDown("b"))
end

T["buttoncluster: buttons without a position take the free ones in order"] = function()
    local cl = GUI.ButtonCluster.new({
        buttons = { { id = "x", position = "bottom" }, { id = "y" }, { id = "z" } },
    })
    A.eq(cl.buttons[1].position, "bottom")
    A.eq(cl.buttons[2].position, "right")
    A.eq(cl.buttons[3].position, "left")
    A.errors(function() GUI.ButtonCluster.new({ buttons = { {}, {}, {}, {}, {} } }) end, "at most four")
end

---------------------------------------------------------------------------
-- TouchPad
---------------------------------------------------------------------------

T["touchpad: drag reports scaled deltas, sensitivity and invertY"] = function()
    local ctx = newCtx()
    local pad = GUI.TouchPad.new({ x = 0, y = 0, w = 300, h = 300, sensitivity = 2, invertY = true })
    ctx:add(pad)
    ctx:update(0)
    local start, look, stop = record(pad, "lookstart"), record(pad, "look"), record(pad, "lookend")

    ctx:touchpressed(1, 100, 100, 0, 0)
    A.eq(#start, 1)
    ctx:touchmoved(1, 110, 105, 0, 0)
    A.eq(#look, 1)
    near(look[1].dx, 20); near(look[1].dy, -10)
    ctx:touchmoved(1, 110, 105, 0, 0) -- no movement: no event
    A.eq(#look, 1)
    ctx:touchreleased(1, 110, 105, 0, 0)
    A.eq(#stop, 1)
end

T["touchpad: a short press that barely moves is a tap, a long or moving one is not"] = function()
    local ctx = newCtx()
    local pad = GUI.TouchPad.new({ x = 0, y = 0, w = 300, h = 300 })
    ctx:add(pad)
    ctx:update(0)
    local taps = record(pad, "tap")

    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:update(0.1)
    ctx:touchreleased(1, 101, 100, 0, 0)
    A.eq(#taps, 1)

    ctx:touchpressed(2, 100, 100, 0, 0)
    ctx:update(0.6)
    ctx:touchreleased(2, 100, 100, 0, 0)
    A.eq(#taps, 1, "too slow")

    ctx:touchpressed(3, 100, 100, 0, 0)
    ctx:touchmoved(3, 160, 100, 0, 0)
    ctx:touchreleased(3, 160, 100, 0, 0)
    A.eq(#taps, 1, "moved too far")
end

T["touchpad: inertia keeps looking after the finger lifts and then stops"] = function()
    local ctx = newCtx()
    local pad = GUI.TouchPad.new({ x = 0, y = 0, w = 300, h = 300, inertia = 5 })
    ctx:add(pad)
    ctx:update(0)
    local look = record(pad, "look")

    ctx:touchpressed(1, 100, 100, 0, 0)
    for i = 1, 5 do
        ctx:touchmoved(1, 100 + i * 10, 100, 0, 0)
        ctx:update(1 / 60)
    end
    ctx:touchreleased(1, 150, 100, 0, 0)
    local before = #look
    ctx:update(1 / 60)
    A.truthy(#look > before, "keeps moving after the release")
    A.truthy(look[#look].dx > 0)

    for _ = 1, 600 do ctx:update(1 / 60) end
    local settled = #look
    ctx:update(1 / 60)
    A.eq(#look, settled, "the inertia dies out")
end

T["touchpad: without inertia nothing happens after the release"] = function()
    local ctx = newCtx()
    local pad = GUI.TouchPad.new({ x = 0, y = 0, w = 300, h = 300 })
    ctx:add(pad)
    ctx:update(0)
    local look = record(pad, "look")
    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:touchmoved(1, 140, 100, 0, 0)
    ctx:update(1 / 60)
    ctx:touchreleased(1, 140, 100, 0, 0)
    local n = #look
    ctx:update(1 / 60)
    A.eq(#look, n)
end

---------------------------------------------------------------------------
-- TouchSlider
---------------------------------------------------------------------------

T["touchslider: vertical slider has its maximum at the top and follows the finger"] = function()
    local ctx = newCtx()
    local s = GUI.TouchSlider.new({ x = 0, y = 0, thickness = 40, length = 200 })
    ctx:add(s)
    ctx:update(0)
    A.eq(s.w, 40); A.eq(s.h, 200)
    local changes = record(s, "change")

    -- thumb travel is [20, 180]; y = 20 is the top (max), y = 180 the bottom (min)
    ctx:touchpressed(1, 20, 20, 0, 0)
    near(s.value, 1)
    ctx:touchmoved(1, 20, 100, 0, 0)
    near(s.value, 0.5)
    ctx:touchmoved(1, 20, 999, 0, 0)
    near(s.value, 0)
    ctx:touchreleased(1, 20, 999, 0, 0)
    A.eq(s.value, 0, "stays where it was left without returnTo")
    A.truthy(#changes >= 3)
end

T["touchslider: horizontal orientation, range and silent setValue"] = function()
    local ctx = newCtx()
    local s = GUI.TouchSlider.new({ x = 0, y = 0, orientation = "horizontal", min = -1, max = 1, thickness = 40, length = 200 })
    ctx:add(s)
    ctx:update(0)
    A.eq(s.w, 200); A.eq(s.h, 40)
    local changes = record(s, "change")

    ctx:touchpressed(1, 100, 20, 0, 0)
    near(s.value, 0)
    ctx:touchmoved(1, 180, 20, 0, 0)
    near(s.value, 1)
    ctx:touchreleased(1, 180, 20, 0, 0)

    local n = #changes
    s:setValue(-0.5, true)
    A.eq(s.value, -0.5)
    A.eq(#changes, n, "silent")
    s:setValue(5)
    A.eq(s.value, 1, "clamped")
end

T["touchslider: returnTo springs the value back when the finger lifts"] = function()
    local ctx = newCtx()
    local s = GUI.TouchSlider.new({ x = 0, y = 0, thickness = 40, length = 200, min = -1, max = 1, returnTo = 0, returnSpeed = 2 })
    ctx:add(s)
    ctx:update(0)

    ctx:touchpressed(1, 20, 20, 0, 0)
    near(s.value, 1)
    ctx:update(1) -- held: no spring
    near(s.value, 1)
    ctx:touchreleased(1, 20, 20, 0, 0)
    ctx:update(0.25) -- 2 ranges/s * range 2 * 0.25 s = 1
    near(s.value, 0)
    ctx:update(1)
    A.eq(s.value, 0)
end

T["touchslider: returnSpeed = 0 snaps back at once"] = function()
    local ctx = newCtx()
    local s = GUI.TouchSlider.new({ x = 0, y = 0, thickness = 40, length = 200, returnTo = 0, returnSpeed = 0 })
    ctx:add(s)
    ctx:update(0)
    ctx:touchpressed(1, 20, 20, 0, 0)
    near(s.value, 1)
    ctx:touchreleased(1, 20, 20, 0, 0)
    A.eq(s.value, 0)
end

---------------------------------------------------------------------------
-- RadialButton
---------------------------------------------------------------------------

-- Four slices with "Up" centered at the top, "Right" at the right, and so on.
local RADIAL = { innerRadius = 20, outerRadius = 90, startAngle = -135 }

local function radialItems(log)
    return {
        { id = "up", text = "Up", action = function() log[#log + 1] = "up" end },
        { id = "right", text = "Right" },
        { id = "down", text = "Down" },
        { id = "left", text = "Left" },
    }
end

T["radialbutton: hold, drag toward a slice and release selects it"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local ran = {}
    local rb = GUI.RadialButton.new({ x = 250, y = 400, size = 80, items = radialItems(ran), holdTime = 0.1, radial = RADIAL })
    ctx:add(rb)
    ctx:update(0)
    local before = #ctx.root.children
    local opened, selected, cancelled = record(rb, "open"), record(rb, "select"), record(rb, "cancel")

    -- a press away from the button does nothing
    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:update(0.2)
    A.falsy(rb:isActive())
    ctx:touchreleased(1, 100, 100, 0, 0)

    ctx:touchpressed(2, 290, 440, 0, 0) -- on the button
    A.truthy(rb:isActive())
    ctx:update(0.05)
    A.falsy(rb:isMenuOpen(), "not open before holdTime")
    ctx:update(0.1)
    A.truthy(rb:isMenuOpen())
    A.eq(#opened, 1)
    local menu = rb:getMenu()
    A.truthy(menu.isOpen)
    -- the wheel is centered on the touch point (290, 440), so dragging up chooses "Up"
    ctx:touchmoved(2, 290, 380, 0, 0)
    A.eq(menu.highlight, 1)
    -- farther than the outer radius still counts: choose "Right" by direction
    ctx:touchmoved(2, 590, 440, 0, 0)
    A.eq(menu.highlight, 2)
    ctx:touchmoved(2, 290, 100, 0, 0)
    A.eq(menu.highlight, 1)
    ctx:touchreleased(2, 290, 100, 0, 0)

    A.eq(#selected, 1)
    A.eq(selected[1].item.id, "up")
    A.eq(table.concat(ran, ","), "up", "the item action ran")
    A.falsy(rb:isMenuOpen())
    A.falsy(menu.isOpen)
    A.eq(#cancelled, 0)
    A.eq(#ctx.root.children, before, "wheel and backdrop were removed")
end

T["radialbutton: lifting over the hub cancels without selecting"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local rb = GUI.RadialButton.new({ x = 100, y = 100, size = 80, items = radialItems({}), holdTime = 0,
        radial = RADIAL })
    ctx:add(rb)
    ctx:update(0)
    local selected, cancelled = record(rb, "select"), record(rb, "cancel")

    ctx:touchpressed(1, 140, 140, 0, 0)
    A.truthy(rb:isMenuOpen(), "holdTime = 0 opens on press")
    ctx:touchreleased(1, 140, 140, 0, 0) -- still at the center
    A.eq(#selected, 0)
    A.eq(#cancelled, 1)
    A.falsy(rb:isMenuOpen())
end

T["radialbutton: a quick tap is an action, no wheel"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local rb = GUI.RadialButton.new({ x = 100, y = 100, size = 80, items = radialItems({}), holdTime = 0.3 })
    ctx:add(rb)
    ctx:update(0)
    local opened, action = record(rb, "open"), record(rb, "action")

    ctx:touchpressed(1, 140, 140, 0, 0)
    ctx:update(0.1)
    ctx:touchreleased(1, 140, 140, 0, 0)
    A.eq(#action, 1)
    A.eq(#opened, 0)
end

T["radialbutton: the wheel can be centered on the button and its cooldown starts after a choice"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local rb = GUI.RadialButton.new({ x = 400, y = 400, size = 80, items = radialItems({}), holdTime = 0, anchor = "button",
        cooldown = 3, radial = RADIAL })
    ctx:add(rb)
    ctx:update(0)

    ctx:touchpressed(1, 440, 440, 0, 0) -- exactly the button center
    local menu = rb:getMenu()
    local mx, my = menu:getGlobalPosition()
    near(mx + menu.w / 2, 440); near(my + menu.h / 2, 440)
    A.falsy(rb:isCoolingDown(), "no cooldown just for opening")
    ctx:touchmoved(1, 440, 300, 0, 0)
    ctx:touchreleased(1, 440, 300, 0, 0)
    A.truthy(rb:isCoolingDown(), "cooldown after a choice")
end

T["radialbutton: mouse events synthesized from the finger do not close or select the wheel"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local rb = GUI.RadialButton.new({ x = 100, y = 100, size = 80, items = radialItems({}), holdTime = 0,
        radial = RADIAL })
    ctx:add(rb)
    ctx:update(0)
    local selected = record(rb, "select")

    ctx:touchpressed(1, 140, 140, 0, 0)
    local menu = rb:getMenu()
    A.truthy(menu.isOpen)
    ctx:mousepressed(140, 60, 1, true, 1)
    ctx:mousereleased(140, 60, 1, true, 1)
    A.truthy(menu.isOpen, "still open")
    A.eq(#selected, 0)
    ctx:touchmoved(1, 140, 60, 0, 0)
    ctx:touchreleased(1, 140, 60, 0, 0)
    A.eq(#selected, 1)
end

T["radialbutton: works with the mouse on a desktop"] = function()
    local ctx = newCtx({ width = 600, height = 600 })
    local rb = GUI.RadialButton.new({ x = 100, y = 100, size = 80, items = radialItems({}), holdTime = 0,
        radial = RADIAL })
    ctx:add(rb)
    ctx:update(0)
    local selected = record(rb, "select")

    ctx:mousemoved(140, 140, 0, 0)
    ctx:mousepressed(140, 140, 1, false, 1)
    A.truthy(rb:isMenuOpen())
    ctx:mousemoved(140, 60, 0, -80)
    ctx:mousereleased(140, 60, 1, false, 1)
    A.eq(#selected, 1)
    A.eq(selected[1].item.id, "up")
end

T["radialmenu: getSliceUnder can ignore the outer radius"] = function()
    local menu = GUI.RadialMenu.new({ items = { { text = "a" }, { text = "b" }, { text = "c" }, { text = "d" } },
        innerRadius = 30, outerRadius = 100 })
    local cx, cy = menu.w / 2, menu.h / 2
    A.eq(menu:getSliceUnder(cx + 400, cy - 400), nil)
    A.eq(menu:getSliceUnder(cx + 400, cy - 400, true), 1)
    A.eq(menu:getSliceUnder(cx, cy, true), 0)
end

---------------------------------------------------------------------------
-- TouchControls
---------------------------------------------------------------------------

T["touchcontrols: fills the screen and anchors controls to the corners"] = function()
    local ctx = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new({ margin = 20 })
    local stick = GUI.Joystick.new({ radius = 50 })
    local cl = GUI.ButtonCluster.new({ size = 120, buttons = { { id = "a" } } })
    local pause = GUI.TouchButton.new({ size = 40 })
    tc:place(stick, "bottomleft")
    tc:place(cl, "bottomright")
    tc:place(pause, "topright", 10, 8)
    ctx:add(tc)
    ctx:update(0)

    A.eq(tc.w, 800); A.eq(tc.h, 400)
    A.eq(stick.x, 20); A.eq(stick.y, 400 - 20 - 100)
    A.eq(cl.x, 800 - 20 - 120); A.eq(cl.y, 400 - 20 - 120)
    A.eq(pause.x, 800 - 10 - 40); A.eq(pause.y, 8)
    A.falsy(tc.hittable)

    -- the window grows: controls follow the new corners
    ctx:resize(1000, 500)
    ctx:update(0)
    A.eq(tc.w, 1000); A.eq(tc.h, 500)
    A.eq(stick.y, 500 - 20 - 100)
    A.eq(cl.x, 1000 - 20 - 120)
    A.eq(pause.x, 1000 - 10 - 40)
end

T["touchcontrols: safe-area insets push the controls inward"] = function()
    local ctx = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new({ margin = 10, safeInsets = { left = 40, top = 0, right = 40, bottom = 20 } })
    local stick = GUI.Joystick.new({ radius = 50 })
    local btn = GUI.TouchButton.new({ size = 60 })
    tc:place(stick, "bottomleft")
    tc:place(btn, "bottomright")
    ctx:add(tc)
    ctx:update(0)

    A.eq(stick.x, 40 + 10); A.eq(stick.y, 400 - 20 - 10 - 100)
    A.eq(btn.x, 800 - 40 - 10 - 60); A.eq(btn.y, 400 - 20 - 10 - 60)

    tc.safeInsets = { left = 0, top = 0, right = 0, bottom = 0 }
    tc:refreshSafeArea()
    ctx:update(0)
    A.eq(stick.x, 10)
end

T["touchcontrols: the overlay lets touches through but its controls take theirs"] = function()
    local ctx = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new()
    local btn = GUI.TouchButton.new({ size = 60 })
    local underneath = GUI.Container.new({ x = 0, y = 0, w = 800, h = 400 })
    tc:place(btn, "bottomleft", 0, 0)
    ctx:add(underneath); ctx:add(tc)
    ctx:update(0)
    A.eq(ctx:hitTest(30, 370), btn)
    A.eq(ctx:hitTest(400, 100), underneath, "empty overlay area is transparent to hit-testing")
end

T["touchcontrols: hide cancels held fingers, show brings the controls back, opacity is applied"] = function()
    local ctx, g = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new()
    local stick = GUI.Joystick.new({ radius = 50, deadzone = 0 })
    tc:place(stick, "bottomleft", 0, 0) -- covers (0, 300) to (100, 400)
    ctx:add(tc)
    ctx:update(0)

    ctx:touchpressed(1, 50, 350, 0, 0)
    A.truthy(stick:isActive())
    tc:hide()
    A.falsy(tc.visible)
    A.falsy(stick:isActive(), "the finger was let go")
    A.eq(stick.magnitude, 0)
    ctx:touchreleased(1, 50, 350, 0, 0)

    tc:show()
    A.truthy(tc.visible)
    tc:toggle()
    A.falsy(tc.visible)
    tc:toggle()

    tc:setOpacity(0.5)
    A.eq(tc.opacity, 0.5)
    tc:setOpacity(3)
    A.eq(tc.opacity, 1)
end

T["touchcontrols: draws every control"] = function()
    local ctx, g = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new()
    tc:place(GUI.Joystick.new({ radius = 50 }), "bottomleft")
    tc:place(GUI.ButtonCluster.new({ size = 120, buttons = { { text = "A" }, { text = "B" } } }), "bottomright")
    tc:place(GUI.TouchSlider.new({}), "topleft")
    ctx:add(tc)
    ctx:update(0)
    ctx:draw()
    A.truthy(H.countCalls(g, "circle") >= 10)
end

T["touch controls: DSL builds them by type name"] = function()
    local ctx = newCtx()
    local root, refs = ctx:build({
        type = "TouchControls", children = {
            { type = "Joystick", id = "stick", radius = 40 },
            { type = "TouchButton", id = "fire", size = 50 },
            { type = "TouchPad", id = "look", w = 100, h = 100 },
            { type = "TouchSlider", id = "throttle" },
            { type = "ButtonCluster", id = "face", buttons = { { id = "a" } } },
            { type = "RadialButton", id = "wheel", items = { { text = "x" } } },
        },
    })
    A.truthy(refs.stick and refs.fire and refs.look and refs.throttle and refs.face and refs.wheel)
    A.eq(refs.stick.radius, 40)
end

---------------------------------------------------------------------------
-- Joystick follow (dynamic stick)
---------------------------------------------------------------------------

T["joystick: follow drags the base along so the finger stays on the edge"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, deadzone = 0, follow = true })
    ctx:add(js)
    ctx:update(0)

    ctx:touchpressed(1, 50, 50, 0, 0)                -- the base is centered at (50, 50)
    ctx:touchmoved(1, 150, 50, 0, 0)                 -- 100 px away: the base moves to (100, 50)
    near(js.vx, 1); near(js.magnitude, 1)
    ctx:touchmoved(1, 100, 50, 0, 0)                 -- back to the new base: neutral
    near(js.vx, 0, 1e-6); near(js.magnitude, 0, 1e-6)
    ctx:touchmoved(1, 60, 50, 0, 0)                  -- 40 px left of the new base
    near(js.vx, -0.8)
    ctx:touchreleased(1, 60, 50, 0, 0)

    -- the base goes back to its place on the next press
    ctx:touchpressed(2, 70, 50, 0, 0)                -- 20 px right of the original center
    near(js.vx, 0.4)
    ctx:touchreleased(2, 70, 50, 0, 0)
end

T["joystick: without follow the base stays put (control)"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, deadzone = 0 })
    ctx:add(js)
    ctx:update(0)
    ctx:touchpressed(1, 50, 50, 0, 0)
    ctx:touchmoved(1, 150, 50, 0, 0)
    ctx:touchmoved(1, 100, 50, 0, 0)
    near(js.vx, 1, 1e-6, "still full right of the fixed base")
    ctx:touchreleased(1, 100, 50, 0, 0)
end

T["joystick: follow also works in floating mode"] = function()
    local ctx = newCtx()
    local js = GUI.Joystick.new({ x = 0, y = 0, w = 300, h = 300, mode = "floating", radius = 40, deadzone = 0, follow = true })
    ctx:add(js)
    ctx:update(0)
    ctx:touchpressed(1, 100, 100, 0, 0)
    ctx:touchmoved(1, 200, 100, 0, 0) -- base follows to (160, 100)
    near(js.vx, 1)
    ctx:touchmoved(1, 120, 100, 0, 0) -- 40 px left of the new base: full left
    near(js.vx, -1)
    ctx:touchreleased(1, 120, 100, 0, 0)
end

---------------------------------------------------------------------------
-- DPad
---------------------------------------------------------------------------

T["dpad: 4 directions follow the sliding finger and report changes"] = function()
    local ctx = newCtx()
    local pad = GUI.DPad.new({ x = 0, y = 0, size = 140 })
    ctx:add(pad)
    ctx:update(0)
    local press, change, release = record(pad, "press"), record(pad, "change"), record(pad, "release")

    ctx:touchpressed(1, 120, 70, 0, 0) -- right of the center (70, 70)
    A.eq(#press, 1)
    A.eq(pad.dir, "right"); A.eq(pad.vx, 1); A.eq(pad.vy, 0)
    A.eq(#change, 1); A.eq(change[1].dir, "right"); A.eq(change[1].previous, nil)

    ctx:touchmoved(1, 125, 72, 0, 0) -- still right: no event
    A.eq(#change, 1)

    ctx:touchmoved(1, 70, 20, 0, 0)
    A.eq(pad.dir, "up"); A.eq(pad.vy, -1)
    A.eq(change[2].previous, "right")
    A.truthy(pad:isDown("up")); A.falsy(pad:isDown("right"))

    ctx:touchmoved(1, 70, 120, 0, 0)
    A.eq(pad:getDirection(), "down")
    local vx, vy = pad:getVector()
    A.eq(vx, 0); A.eq(vy, 1)

    ctx:touchreleased(1, 70, 120, 0, 0)
    A.eq(pad.dir, nil); A.eq(pad.vx, 0); A.eq(pad.vy, 0)
    A.eq(change[#change].dir, nil, "back to neutral")
    A.eq(change[#change].previous, "down")
    A.eq(#release, 1)
end

T["dpad: 4-direction sectors split on the diagonals, the middle is neutral"] = function()
    local ctx = newCtx()
    local pad = GUI.DPad.new({ x = 0, y = 0, size = 140, deadzone = 0.2 })
    ctx:add(pad)
    ctx:update(0)
    local change = record(pad, "change")

    ctx:touchpressed(1, 75, 70, 0, 0) -- 5 px from the center, inside the deadzone (14 px)
    A.eq(pad.dir, nil); A.eq(#change, 0)
    ctx:touchmoved(1, 100, 105, 0, 0) -- 49 degrees below the right axis: past the 45 degree split, so down
    A.eq(pad.dir, "down")
    ctx:touchmoved(1, 110, 100, 0, 0) -- 37 degrees: right
    A.eq(pad.dir, "right")
    ctx:touchmoved(1, 30, 100, 0, 0)  -- 143 degrees: left
    A.eq(pad.dir, "left")
    ctx:touchreleased(1, 30, 100, 0, 0)
end

T["dpad: 8 directions include the diagonals, and a diagonal holds both parts"] = function()
    local ctx = newCtx()
    local pad = GUI.DPad.new({ x = 0, y = 0, size = 140, directions = 8 })
    ctx:add(pad)
    ctx:update(0)

    ctx:touchpressed(1, 120, 20, 0, 0)
    A.eq(pad.dir, "upright"); A.eq(pad.vx, 1); A.eq(pad.vy, -1)
    A.truthy(pad:isDown("up")); A.truthy(pad:isDown("right"))
    A.falsy(pad:isDown("left")); A.falsy(pad:isDown("down"))
    A.truthy(pad:isDown("upright"))

    ctx:touchmoved(1, 20, 120, 0, 0)
    A.eq(pad.dir, "downleft")
    ctx:touchmoved(1, 20, 20, 0, 0)
    A.eq(pad.dir, "upleft")
    ctx:touchmoved(1, 130, 60, 0, 0) -- slightly above the horizontal axis (under 22.5 degrees): right
    A.eq(pad.dir, "right")
    ctx:touchreleased(1, 130, 60, 0, 0)
end

T["dpad: only 4 or 8 directions are allowed"] = function()
    A.errors(function() GUI.DPad.new({ directions = 6 }) end, "4 or 8")
end

---------------------------------------------------------------------------
-- AimButton
---------------------------------------------------------------------------

local function newAim(props)
    props = props or {}
    props.x, props.y, props.size = 100, 100, 60
    props.aimRadius = props.aimRadius or 90
    props.deadzone = props.deadzone or 0.2
    return GUI.AimButton.new(props)
end

T["aimbutton: drag to aim and lift to cast, with the range and direction"] = function()
    local ctx = newCtx()
    local b = newAim({ cooldown = 3 })
    ctx:add(b)
    ctx:update(0)
    local press, aim, cast, release = record(b, "press"), record(b, "aim"), record(b, "cast"), record(b, "release")

    ctx:touchpressed(1, 130, 130, 0, 0) -- center of the button
    A.eq(#press, 1)
    A.falsy(b:isCoolingDown(), "the cooldown does not start on press")
    ctx:touchmoved(1, 130 + 90, 130, 0, 0) -- full range to the right
    A.eq(#aim, 1)
    near(aim[1].vx, 1); near(aim[1].magnitude, 1); near(aim[1].distance, 90)
    A.truthy(aim[1].aimed); A.truthy(b.aiming)

    ctx:touchmoved(1, 130, 130 + 54, 0, 0) -- 54 px below: 0.6 of the radius, (0.6 - 0.2) / 0.8 = 0.5
    near(b.vy, 0.5); near(b.magnitude, 0.5); near(b.angle, math.pi / 2)

    ctx:touchreleased(1, 130, 184, 0, 0)
    A.eq(#cast, 1)
    near(cast[1].vy, 0.5); near(cast[1].magnitude, 0.5); A.truthy(cast[1].aimed)
    A.eq(#release, 1)
    A.truthy(b:isCoolingDown(), "the cooldown starts when the ability is cast")
    A.eq(b.vx, 0); A.eq(b.magnitude, 0); A.falsy(b.aiming)
end

T["aimbutton: a tap or a lift inside the deadzone casts without aiming"] = function()
    local ctx = newCtx()
    local b = newAim()
    ctx:add(b)
    ctx:update(0)
    local cast, aim = record(b, "cast"), record(b, "aim")

    ctx:touchpressed(1, 130, 130, 0, 0)
    ctx:touchreleased(1, 130, 130, 0, 0)
    A.eq(#cast, 1); A.falsy(cast[1].aimed); A.eq(cast[1].magnitude, 0)

    ctx:touchpressed(2, 130, 130, 0, 0)
    ctx:touchmoved(2, 140, 130, 0, 0) -- 10 px: under the deadzone (18 px)
    ctx:touchreleased(2, 140, 130, 0, 0)
    A.eq(#cast, 2); A.falsy(cast[2].aimed)
    A.eq(#aim, 0, "no aim inside the deadzone")
end

T["aimbutton: cooldown blocks the next press, and cancelling does not cast"] = function()
    local ctx = newCtx()
    local b = newAim({ cooldown = 2 })
    ctx:add(b)
    ctx:update(0)
    local cast, cancel, blocked, ready = record(b, "cast"), record(b, "cancel"), record(b, "blocked"), record(b, "ready")

    ctx:touchpressed(1, 130, 130, 0, 0)
    ctx:touchreleased(1, 130, 130, 0, 0)
    A.eq(#cast, 1)
    ctx:touchpressed(2, 130, 130, 0, 0)
    A.eq(#blocked, 1); A.falsy(b:isActive())
    ctx:touchreleased(2, 130, 130, 0, 0)
    ctx:update(2.1)
    A.eq(#ready, 1)

    ctx:touchpressed(3, 130, 130, 0, 0)
    ctx:touchmoved(3, 200, 130, 0, 0)
    b:setEnabled(false) -- taken away mid-aim
    A.eq(#cancel, 1)
    A.eq(#cast, 1, "no cast")
    A.falsy(b:isCoolingDown())
    A.eq(b.magnitude, 0)
    ctx:touchreleased(3, 200, 130, 0, 0)
end

T["aimbutton: draws the ring, the line and the dot while aiming"] = function()
    local ctx, g = newCtx()
    local b = newAim()
    ctx:add(b)
    ctx:update(0)
    ctx:draw()
    local idle = H.countCalls(g, "circle")
    ctx:touchpressed(1, 130, 130, 0, 0)
    ctx:touchmoved(1, 200, 130, 0, 0)
    g.calls = {}
    ctx:draw()
    A.truthy(H.countCalls(g, "circle") >= idle + 2, "aim ring and dot")
    A.truthy(H.countCalls(g, "line") >= 1, "aim line")
    ctx:touchreleased(1, 200, 130, 0, 0)
end

---------------------------------------------------------------------------
-- SteeringWheel
---------------------------------------------------------------------------

-- Local point on a wheel of size 200 (center 100, 100) at `degrees` clockwise from the right, 80 px from the center.
local function onWheel(degrees)
    local a = math.rad(degrees)
    return 100 + 80 * math.cos(a), 100 + 80 * math.sin(a)
end

T["steeringwheel: turning the finger turns the wheel and clamps at maxAngle"] = function()
    local ctx = newCtx()
    local w = GUI.SteeringWheel.new({ x = 0, y = 0, size = 200, maxAngle = 90 })
    ctx:add(w)
    ctx:update(0)
    local change, press, release = record(w, "change"), record(w, "press"), record(w, "release")

    local x, y = onWheel(0)
    ctx:touchpressed(1, x, y, 0, 0)
    A.eq(#press, 1)
    A.eq(w.angle, 0, "touching alone does not turn it")
    x, y = onWheel(45); ctx:touchmoved(1, x, y, 0, 0)
    near(w.angle, 45, 1e-6); near(w.value, 0.5)
    A.eq(change[#change].angle, w.angle)
    x, y = onWheel(90); ctx:touchmoved(1, x, y, 0, 0)
    near(w.value, 1)
    x, y = onWheel(180); ctx:touchmoved(1, x, y, 0, 0)
    near(w.angle, 90, 1e-6, "clamped at maxAngle")
    near(w:getValue(), 1)
    x, y = onWheel(180); ctx:touchreleased(1, x, y, 0, 0)
    A.eq(#release, 1)
end

T["steeringwheel: turning the other way gives negative values, and the angle does not jump across 180"] = function()
    local ctx = newCtx()
    local w = GUI.SteeringWheel.new({ x = 0, y = 0, size = 200, maxAngle = 120 })
    ctx:add(w)
    ctx:update(0)

    local x, y = onWheel(170)
    ctx:touchpressed(1, x, y, 0, 0)
    x, y = onWheel(190); ctx:touchmoved(1, x, y, 0, 0) -- 190 is -170: a 20 degree turn, not -340
    near(w.angle, 20, 1e-6)
    x, y = onWheel(150); ctx:touchmoved(1, x, y, 0, 0)
    near(w.angle, -20, 1e-6)
    near(w.value, -20 / 120)
    ctx:touchreleased(1, x, y, 0, 0)
end

T["steeringwheel: springs back to the center after release, instantly with returnSpeed = 0"] = function()
    local ctx = newCtx()
    local w = GUI.SteeringWheel.new({ x = 0, y = 0, size = 200, maxAngle = 90, returnSpeed = 4 })
    ctx:add(w)
    ctx:update(0)

    local x, y = onWheel(0)
    ctx:touchpressed(1, x, y, 0, 0)
    x, y = onWheel(60); ctx:touchmoved(1, x, y, 0, 0)
    near(w.angle, 60, 1e-6)
    ctx:update(1) -- held: no spring
    near(w.angle, 60, 1e-6)
    ctx:touchreleased(1, x, y, 0, 0)
    ctx:update(0.1) -- 4 * 90 deg/s * 0.1 s = 36 deg
    near(w.angle, 24, 1e-6)
    ctx:update(0.5)
    A.eq(w.angle, 0)
    A.eq(w.value, 0)

    local snap = GUI.SteeringWheel.new({ x = 220, y = 0, size = 200, returnSpeed = 0 })
    ctx:add(snap)
    ctx:update(0)
    ctx:touchpressed(2, 220 + 180, 100, 0, 0)
    ctx:touchmoved(2, 220 + 100, 100 + 80, 0, 0)
    A.truthy(snap.angle > 0)
    ctx:touchreleased(2, 220 + 100, 180, 0, 0)
    A.eq(snap.angle, 0)
end

T["steeringwheel: autoCenter = false keeps the angle, and the finger at the center is ignored"] = function()
    local ctx = newCtx()
    local w = GUI.SteeringWheel.new({ x = 0, y = 0, size = 200, autoCenter = false })
    ctx:add(w)
    ctx:update(0)

    local x, y = onWheel(0)
    ctx:touchpressed(1, x, y, 0, 0)
    x, y = onWheel(30); ctx:touchmoved(1, x, y, 0, 0)
    ctx:touchmoved(1, 100, 101, 0, 0) -- right at the hub: no angle to read
    near(w.angle, 30, 1e-6)
    ctx:touchreleased(1, 100, 101, 0, 0)
    ctx:update(5)
    near(w.angle, 30, 1e-6, "stays where it was left")

    w:setAngle(-500, true)
    A.eq(w.angle, -90, "setAngle clamps")
    w:setValue(0.5)
    near(w.angle, 45)
end

T["new touch controls: draw, DSL and TouchControls placement"] = function()
    local ctx, g = newCtx({ width = 800, height = 400 })
    local tc = GUI.TouchControls.new()
    local pad = tc:place(GUI.DPad.new({ directions = 8, size = 120 }), "bottomleft")
    local wheel = tc:place(GUI.SteeringWheel.new({ size = 120 }), "bottomright")
    local aim = tc:place(GUI.AimButton.new({ size = 60 }), "topright")
    local stick = tc:place(GUI.Joystick.new({ radius = 40, follow = true }), "topleft")
    ctx:add(tc)
    ctx:update(0)
    A.eq(pad.x, 24); A.eq(wheel.x, 800 - 24 - 120)
    ctx:touchpressed(1, 40, 340, 0, 0) -- pad: held while drawing, to exercise the active colors
    ctx:draw()
    A.truthy(H.countCalls(g, "polygon") >= 4, "dpad arrows")
    ctx:touchreleased(1, 40, 340, 0, 0)

    local root, refs = ctx:build({
        type = "Container", children = {
            { type = "DPad", id = "dp", directions = 8 },
            { type = "AimButton", id = "aim", aimRadius = 70 },
            { type = "SteeringWheel", id = "sw", maxAngle = 45 },
            { type = "Joystick", id = "js", follow = true },
        },
    })
    A.eq(refs.dp.directions, 8); A.eq(refs.aim.aimRadius, 70); A.eq(refs.sw.maxAngle, 45); A.truthy(refs.js.follow)
end

---------------------------------------------------------------------------
-- Neutral look (independent of the theme), faded when disabled
---------------------------------------------------------------------------

-- Context whose fake love.graphics also creates textures and quads, and records the alpha of every circle.
local function newIconCtx(opts)
    local ctx, g = newCtx(opts)
    function g.newImage(path) return { path = path, setFilter = function() end } end
    function g.newQuad(x, y, w, h) return { x, y, w, h } end
    g.circleAlpha = {}
    local circle = g.circle
    function g.circle(...) g.circleAlpha[#g.circleAlpha + 1] = g.color[4]; circle(...) end
    return ctx, g
end

-- Draw calls that use a quad (icons): { "draw", img, quad, x, y, rotation, sx, sy, ox, oy }.
local function iconDraws(g)
    local out = {}
    for _, c in ipairs(g.calls) do
        if c[1] == "draw" and type(c[3]) == "table" then out[#out + 1] = c end
    end
    return out
end

local function textCalls(g)
    return H.countCalls(g, "print") + H.countCalls(g, "printf")
end

T["look: the controls ignore the theme, an instance style still wins"] = function()
    local red = { 1, 0, 0, 1 }
    local themed = GUI.Theme.new({ name = "loud", colors = { text = { 0, 0, 0 }, accent = { 1, 0, 0 } },
        styles = { default = { fg = "@text", radius = 9 },
            touchbutton = { face = red, textColor = red }, joystick = { base = red }, dpad = { arm = red } } })
    local ctx = newCtx({ theme = themed })
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 60, text = "A" })
    local js = GUI.Joystick.new({ x = 100, y = 0, radius = 40 })
    local pad = GUI.DPad.new({ x = 200, y = 0 })
    ctx:add(b); ctx:add(js); ctx:add(pad)
    ctx:update(0)

    A.eq(b:look("face", "fallback"), "fallback", "a theme style is not consulted")
    A.eq(js:look("base", "fallback"), "fallback")
    A.eq(pad:look("arm", "fallback"), "fallback")
    A.eq(b:look("textColor", "x"), "x", "not even the default fg or radius leak in")

    b.style = { face = { 0, 1, 0, 0.5 }, outline = "@accent" }
    A.eq(b:look("face")[2], 1, "instance style wins")
    A.eq(b:look("outline"), themed.colors.accent, "a @token in an instance style resolves with the theme colors")

    -- same neutral look in a dark and a light theme
    local dark, light = newCtx({ theme = "dark" }), newCtx({ theme = "light" })
    local b2 = GUI.TouchButton.new({ size = 60 })
    local b3 = GUI.TouchButton.new({ size = 60 })
    dark:add(b2); light:add(b3)
    A.eq(b2:look("face", "same"), b3:look("face", "same"))
end

T["look: a disabled control is drawn faded"] = function()
    local ctx, g = newIconCtx()
    local on = GUI.TouchButton.new({ x = 0, y = 0, size = 60, text = "A" })
    local off = GUI.TouchButton.new({ x = 100, y = 0, size = 60, text = "B", enabled = false })
    ctx:add(on); ctx:add(off)
    ctx:update(0)
    ctx:draw()
    -- two circles per button (disc, outline): enabled first, then disabled
    local a = g.circleAlpha
    A.eq(#a, 4)
    near(a[1], 0.2); near(a[2], 0.55)
    near(a[3], 0.2 * 0.4); near(a[4], 0.55 * 0.4)
    A.eq(ctx.renderer.alpha, 1, "the renderer alpha is restored")
end

T["look: every control draws without any theme styles"] = function()
    local bare = GUI.Theme.new({ name = "bare", colors = { text = { 1, 1, 1 }, accent = { 1, 0, 0 } },
        styles = { default = { fg = "@text" } } })
    local ctx, g = newIconCtx({ theme = bare, width = 800, height = 400 })
    local tc = GUI.TouchControls.new()
    tc:place(GUI.Joystick.new({ radius = 40 }), "bottomleft")
    tc:place(GUI.DPad.new({ directions = 8 }), "bottomright")
    tc:place(GUI.TouchButton.new({ text = "A", cooldown = 2 }), "topleft")
    tc:place(GUI.AimButton.new({ text = "F" }), "topright", 120, 20)
    tc:place(GUI.SteeringWheel.new({}), "topright", 200, 120)
    tc:place(GUI.TouchSlider.new({}), "bottomleft", 200, 20)
    ctx:add(tc)
    ctx:update(0)
    ctx:draw()
    A.truthy(H.countCalls(g, "circle") > 10)
end

T["dpad: the keys keep the same shapes while a direction is held"] = function()
    local ctx, g = newCtx()
    local pad = GUI.DPad.new({ x = 0, y = 0, size = 140, directions = 8 })
    ctx:add(pad)
    ctx:update(0)
    ctx:draw()
    local idlePolys = H.countCalls(g, "polygon")
    A.truthy(idlePolys >= 12, "four keys (fill and outline) and four arrows")
    ctx:touchpressed(1, 120, 20, 0, 0) -- up and right
    g.calls = {}
    ctx:draw()
    A.eq(H.countCalls(g, "polygon"), idlePolys, "same shapes, the held keys only change color")
    ctx:touchreleased(1, 120, 20, 0, 0)
end

---------------------------------------------------------------------------
-- Cooldown display
---------------------------------------------------------------------------

T["cooldown: only the countdown is shown over the pie, the label is hidden"] = function()
    local ctx, g = newIconCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 80, text = "Fire", cooldown = 5 })
    ctx:add(b)
    ctx:update(0)
    ctx:draw()
    A.eq(textCalls(g), 1, "ready: the label")
    A.eq(H.countCalls(g, "arc"), 0)

    ctx:touchpressed(1, 40, 40, 0, 0)
    ctx:touchreleased(1, 40, 40, 0, 0)
    ctx:update(1)
    g.calls = {}
    ctx:draw()
    A.eq(textCalls(g), 1, "cooling down: just the countdown, not the label too")
    A.eq(H.countCalls(g, "arc"), 1)

    b.showCooldownText = false
    g.calls = {}
    ctx:draw()
    A.eq(textCalls(g), 0, "no countdown requested: nothing printed, the pie is the display")

    b.showCooldownText = true
    b:resetCooldown()
    g.calls = {}
    ctx:draw()
    A.eq(textCalls(g), 1, "the label is back when ready")
end

T["cooldown: an icon stays, dimmed, under the countdown"] = function()
    local ctx, g = newIconCtx()
    local b = GUI.TouchButton.new({ x = 0, y = 0, size = 80, icon = "flat-icons-large:fire", cooldown = 5 })
    ctx:add(b)
    ctx:update(0)
    ctx:draw()
    A.eq(#iconDraws(g), 1)
    A.eq(textCalls(g), 0, "an icon button prints no text while ready")

    ctx:touchpressed(1, 40, 40, 0, 0)
    ctx:touchreleased(1, 40, 40, 0, 0)
    ctx:update(1)
    g.calls = {}
    ctx:draw()
    A.eq(#iconDraws(g), 1, "the icon is still there")
    A.eq(textCalls(g), 1, "with the countdown printed on it")
    A.eq(ctx.renderer.alpha, 1, "alpha restored after dimming")
end

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------

T["icons: the flat packs are registered, complete and on a regular grid"] = function()
    local Icons = GUI.Icons
    local large, small = Icons.getSet("flat-icons-large"), Icons.getSet("flat-icons")
    A.truthy(large and small)
    A.eq(large.size, 96); A.eq(small.size, 48)
    A.eq(large.filter, "linear"); A.eq(small.filter, "linear")
    A.eq(Icons.getSet("fatcow").filter, "nearest", "the old sets keep nearest filtering")

    local n = 0
    for name, pos in pairs(large.icons) do
        n = n + 1
        local sp = small.icons[name]
        A.truthy(sp, name .. " exists in both sizes")
        A.eq(pos[1] / 98, sp[1] / 50, name .. ": same column")
        A.eq(pos[2] / 98, sp[2] / 50, name .. ": same row")
        A.eq(pos[1] % 98, 0); A.eq(pos[2] % 98, 0)
        A.truthy(pos[1] + large.size <= large.width and pos[2] + large.size <= large.height, name .. " inside the large sheet")
        A.truthy(sp[1] + small.size <= small.width and sp[2] + small.size <= small.height, name .. " inside the small sheet")
    end
    A.eq(n, 42)
    A.eq(Icons.size("flat-icons-large:fire"), 96)
    A.eq(Icons.size("flat-icons:fire"), 48)
    A.truthy(Icons.has("flat-icons-large:steering_wheel"))
    A.falsy(Icons.has("flat-icons:nao_existe"))

    -- the real sheets have the size the indexes say
    local img = love.image.newImageData("love-gui/assets/icons/flat-icons-large.png")
    A.eq(img:getWidth(), large.width); A.eq(img:getHeight(), large.height)
    img = love.image.newImageData("love-gui/assets/icons/flat-icons.png")
    A.eq(img:getWidth(), small.width); A.eq(img:getHeight(), small.height)

    -- bare names: the flat sets come after FatCow and Food
    A.eq(Icons.resolve("crosshair").name, "flat-icons-large", "a name only the flat set has")
    A.eq(Icons.resolve("star").name, "fatcow", "a name FatCow also has finds FatCow first")
    A.eq(Icons.resolve("flat-icons-large:star").name, "flat-icons-large")
end

T["icons: the filter of a set is applied to its texture"] = function()
    local ctx, g = newIconCtx()
    local filters = {}
    function g.newImage(path) return { path = path, setFilter = function(_, a, b) filters[path] = a .. "/" .. b end } end
    ctx.renderer:icon("flat-icons-large:play", 0, 0, 32)
    ctx.renderer:icon("accept_button", 0, 0)
    A.eq(filters["love-gui/assets/icons/flat-icons-large.png"], "linear/linear")
    A.eq(filters["love-gui/assets/icons/fatcow.png"], "nearest/nearest")
end

T["icons: Renderer:icon turns the icon around its center"] = function()
    local ctx, g = newIconCtx()
    local r = ctx.renderer
    r:icon("flat-icons-large:play", 10, 20, 48)
    local c = iconDraws(g)[1]
    A.eq(c[4], 10); A.eq(c[5], 20); A.eq(c[6], 0)
    near(c[7], 0.5)

    g.calls = {}
    r:icon("flat-icons-large:play", 10, 20, 48, nil, math.pi / 2)
    c = iconDraws(g)[1]
    near(c[4], 10 + 24); near(c[5], 20 + 24)   -- drawn from the center...
    near(c[6], math.pi / 2)
    near(c[9], 48); near(c[10], 48)            -- ...with the origin at the middle of the 96 px icon
end

T["icons: a TouchButton draws its icon centered, scaled to iconSize, instead of the text"] = function()
    local ctx, g = newIconCtx()
    local b = GUI.TouchButton.new({ x = 100, y = 50, size = 80, text = "A", icon = "flat-icons-large:fire", iconSize = 48 })
    ctx:add(b)
    ctx:update(0)
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 1)
    near(d[1][7], 0.5, 1e-6, "48 px out of a 96 px icon")
    A.eq(d[1][4], 100 + 40 - 24); A.eq(d[1][5], 50 + 40 - 24)
    A.eq(textCalls(g), 0, "the icon wins over the text")

    -- default size: half the button; an unknown icon falls back to the text
    local b2 = GUI.TouchButton.new({ x = 300, y = 50, size = 80, text = "B", icon = "flat-icons-large:nao_existe" })
    ctx:add(b2)
    ctx:update(0)
    g.calls = {}
    ctx:draw()
    A.eq(#iconDraws(g), 1, "only the first button has an icon")
    A.eq(textCalls(g), 1, "the unknown icon falls back to the text")
    b2.icon = "flat-icons-large:play"
    g.calls = {}
    ctx:draw()
    d = iconDraws(g)
    A.eq(#d, 2)
    near(d[2][7], 40 / 96, 1e-6, "default size is the radius (half the button)")
end

T["icons: AimButton, RadialButton and ButtonCluster buttons take icons too"] = function()
    local ctx, g = newIconCtx({ width = 800, height = 400 })
    local aim = GUI.AimButton.new({ x = 0, y = 0, size = 60, icon = "flat-icons-large:crosshair" })
    local wheel = GUI.RadialButton.new({ x = 100, y = 0, size = 60, icon = "flat-icons:star", items = { { text = "a" } } })
    local cl = GUI.ButtonCluster.new({ x = 200, y = 0, size = 160, buttons = {
        { id = "a", icon = "flat-icons-large:sword" }, { id = "b", icon = "flat-icons-large:shield", iconSize = 20 } } })
    ctx:add(aim); ctx:add(wheel); ctx:add(cl)
    ctx:update(0)
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 4)
    near(d[1][7], 30 / 96, 1e-6); near(d[2][7], 30 / 48, 1e-6)
    near(d[4][7], 20 / 96, 1e-6, "the cluster passes iconSize through")
end

T["icons: the joystick knob, the slider thumb and the wheel hub can carry an icon"] = function()
    local ctx, g = newIconCtx({ width = 800, height = 400 })
    local js = GUI.Joystick.new({ x = 0, y = 0, radius = 50, icon = "flat-icons-large:crosshair" })
    local sl = GUI.TouchSlider.new({ x = 150, y = 0, thickness = 40, length = 150, icon = "flat-icons-large:fire", iconSize = 24 })
    local sw = GUI.SteeringWheel.new({ x = 250, y = 0, size = 100, icon = "flat-icons-large:steering_wheel" })
    ctx:add(js); ctx:add(sl); ctx:add(sw)
    ctx:update(0)
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 3)
    -- knob: centered on the stick at rest, 1.1 * knob radius (0.45 * 50) wide
    near(d[1][4], 50 - 24.75 / 2, 1)
    near(d[1][7], 24.75 / 96, 1e-6)
    near(d[2][7], 24 / 96, 1e-6, "slider thumb icon uses iconSize")
    near(d[3][7], 20 / 96, 1e-6, "wheel hub icon is 0.4 of the radius (50)")

    -- the knob icon follows the knob
    ctx:touchpressed(1, 50, 50, 0, 0)
    ctx:touchmoved(1, 50 + 50, 50, 0, 0)
    g.calls = {}
    ctx:draw()
    d = iconDraws(g)
    A.truthy(d[1][4] > 60, "the icon moved with the knob")
    ctx:touchreleased(1, 100, 50, 0, 0)
end

T["icons: the DPad turns one icon along each key, or takes one icon per key"] = function()
    local ctx, g = newIconCtx({ width = 800, height = 400 })
    local pad = GUI.DPad.new({ x = 0, y = 0, size = 140, icon = "flat-icons-large:arrow_right" })
    ctx:add(pad)
    ctx:update(0)
    ctx:draw()
    local d = iconDraws(g)
    A.eq(#d, 4)
    -- order of the keys in drawSelf: up, down, left, right
    near(d[1][6], -math.pi / 2); near(d[2][6], math.pi / 2); near(d[3][6], math.pi); near(d[4][6], 0)
    A.eq(H.countCalls(g, "polygon"), 8, "no arrow triangles: just the four keys (fill and outline)")

    local own = GUI.DPad.new({ x = 200, y = 0, size = 140, icons = { up = "flat-icons-large:chevrons_up", left = "flat-icons-large:fire" } })
    ctx:add(own)
    ctx:update(0)
    g.calls = {}
    ctx:draw()
    local polys = H.countCalls(g, "polygon")
    d = iconDraws(g)
    A.eq(#d, 4 + 2, "the first pad still draws its four, the second adds two icons")
    A.eq(polys, 8 + (8 + 2), "first pad: four keys; second pad: four keys plus the two arrows that kept their triangle")
end

return T
