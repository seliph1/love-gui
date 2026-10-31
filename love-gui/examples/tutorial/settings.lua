local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Settings", x = 40, y = 30, w = 340, h = 440 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 8 })

    local function text(s) return GUI.Label.new({ text = s, layoutProps = { height = "auto" } }) end

    win:add(text("Audio"))
    win:add(GUI.Separator.new())
    local sound = win:add(GUI.Checkbox.new({ text = "Sound on", checked = true, layoutProps = { height = "auto" } }))
    local volumeLabel = win:add(text("Volume: 60"))
    local volume = win:add(GUI.Slider.new({ min = 0, max = 100, step = 5, value = 60, h = 20 }))

    win:add(text("Video"))
    win:add(GUI.Separator.new())
    win:add(GUI.Toggle.new({ text = "Fullscreen", layoutProps = { height = "auto" } }))
    for i, name in ipairs({ "Low", "Medium", "High" }) do
        win:add(GUI.Radio.new({ text = name .. " quality", group = "quality", checked = (i == 2),
            layoutProps = { height = "auto" } }))
    end

    win:add(text("Language"))
    local language = win:add(GUI.Dropdown.new({ options = { "English", "Português", "Español" }, selected = 1, h = 26 }))

    local bar = win:add(GUI.ProgressBar.new({ value = 0, layoutProps = { height = "auto" } }))
    local apply = win:add(GUI.Button.new({ text = "Apply", h = 30 }))

    -- The volume only makes sense with the sound on.
    sound:on("change", function(ev)
        volume:setEnabled(ev.value)
        volumeLabel:setText(ev.value and ("Volume: " .. volume.value) or "Volume: muted")
    end)
    volume:on("change", function(ev) volumeLabel:setText("Volume: " .. ev.value) end)

    apply:on("action", function()
        bar:setValue(1)
        GUI.Toast.show(gui, "Language: " .. language:getValue() .. ", volume " .. volume.value)
    end)
    GUI.Tooltip.attach(apply, "Saves the preferences", { delay = 0.4 })

    return win
end
