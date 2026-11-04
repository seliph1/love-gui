local GUI = require("love-gui")
local Label, TextInput, Checkbox, Button = GUI.Label, GUI.TextInput, GUI.Checkbox, GUI.Button

return function(gui)
    local win = gui:createWindow { title = "Sign in", x = 40, y = 40, w = 300, h = 270 }
    win:flex { direction = "column", padding = 12, gap = 6 }

    local user, pass, remember, status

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

    user = TextInput { placeholder = "your name", h = 26, on = { submit = function() pass:focus() end } }
    pass = TextInput { password = true, h = 26, on = { submit = submit } } -- Enter also submits
    remember = Checkbox("Remember me", { h = "auto" })
    status = Label { wrap = true, h = "auto" }

    win:add(
        Label("Username", { h = "auto" }), user,
        Label("Password", { h = "auto" }), pass,
        remember,
        Button("Sign in", submit, { h = 30 }),
        status
    )

    user:focus()
    return win
end
