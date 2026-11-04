local GUI = require("love-gui")

-- Switching the theme at runtime and animations.
return function(gui)
    local win = gui:createWindow({ title = "Themes and animation", x = 40, y = 40, w = 360, h = 250 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    -- Theme picker: Theme.list() returns only the themes that are available.
    win:add(GUI.Label.new({ text = "Theme", layoutProps = { height = "auto" } }))
    local themes = GUI.Theme.list()
    local picker = win:add(GUI.Dropdown.new({ options = themes, h = 26 }))
    for i, name in ipairs(themes) do
        if name == "dark" then picker:setSelected(i, true) end
    end
    picker:on("change", function(ev) gui:setTheme(ev.value) end)

    -- Track with an "absolute" layout: the children keep x/y, so they can be animated.
    local track = win:add(GUI.Container.new({ layoutProps = { height = 50 } }))
    track:setLayout("absolute")
    local box = track:add(GUI.Container.new({ x = 8, y = 8, w = 34, h = 34 }))

    local go = win:add(GUI.Button.new({ text = "Move the box", h = 28 }))
    local fade = win:add(GUI.Button.new({ text = "Flash the window", h = 28 }))

    local atRight = false
    go:on("action", function()
        atRight = not atRight
        box:animate({ x = atRight and (track.w - 42) or 8 }, { duration = 0.5, easing = "cubicOut" })
    end)

    fade:on("action", function()
        win:animate({ opacity = 0.3 }, {
            duration = 0.25,
            onComplete = function() win:animate({ opacity = 1 }, { duration = 0.25 }) end,
        })
    end)

    return win
end
