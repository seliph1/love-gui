local GUI = require("love-gui")

return function(gui)
    local win = gui:createWindow({ title = "Sign in", x = 40, y = 40, w = 300, h = 270 })
    win:setLayout("flex", { direction = "column", padding = 12, gap = 6 })

    win:add(GUI.Label.new({ text = "Username", layoutProps = { height = "auto" } }))
    local user = win:add(GUI.TextInput.new({ placeholder = "your name", h = 26 }))

    win:add(GUI.Label.new({ text = "Password", layoutProps = { height = "auto" } }))
    local pass = win:add(GUI.TextInput.new({ password = true, h = 26 }))

    local remember = win:add(GUI.Checkbox.new({ text = "Remember me", layoutProps = { height = "auto" } }))
    local enter = win:add(GUI.Button.new({ text = "Sign in", h = 30 }))
    local status = win:add(GUI.Label.new({ text = "", wrap = true, layoutProps = { height = "auto" } }))

    local function submit()
        if user:getText() == "" then
            status.style = { fg = { 1, 0.45, 0.45 } }
            status:setText("Enter the username.")
            user:focus()
        elseif pass:getText() ~= "1234" then
            status.style = { fg = { 1, 0.45, 0.45 } }
            status:setText("Wrong password (hint: 1234).")
            pass:selectAll()
            pass:focus()
        else
            status.style = { fg = { 0.45, 1, 0.55 } }
            status:setText("Welcome, " .. user:getText() .. "!")
            GUI.Toast.show(gui, "Signed in" .. (remember.checked and " (remembered)" or ""), { kind = "success" })
        end
    end

    enter:on("action", submit)
    pass:on("submit", submit) -- Enter in the password field also submits
    user:on("submit", function() pass:focus() end)

    user:focus()
    return win
end
